# frozen_string_literal: true

# What a visitor wrote to themselves, sent back once, the first time the S&P 500 closes 10% or 20% below its high
# after it was written, then deleted (docs/adr/0049-letters-to-yourself.md).
class Letter < ApplicationRecord
  FALLS = [10, 20].freeze
  MAX_LENGTH = 5_000
  UNCONFIRMED_LIFE = 2.days
  REMINDER_EVERY = 1.year
  # Each one sends a confirmation: a stranger's address gets no more than this.
  PER_ADDRESS = 3
  # Each email brings a new link, and the reminders come once a year.
  LINK_LIFE = REMINDER_EVERY + 1.month
  # How long a letter whose email may have gone without our knowing waits for the owner to look (ADR 0049).
  HELD_LIFE = 30.days
  # Nothing tried yet for the email that comes next: what became of the one before says nothing of it.
  UNTRIED = { attempted_at: nil, held_at: nil, refusals: 0, first_refused_at: nil }.freeze

  encrypts :body
  encrypts :email, deterministic: true

  has_secure_token :link_secret
  # Tied to a secret of the row, so that a link dies with its letter even if a restored backup gives its id again.
  generates_token_for(:letter, expires_in: LINK_LIFE) { link_secret }

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :email, presence: true, length: { maximum: 254 }, format: { with: Devise.email_regexp }
  validates :body, presence: true, length: { maximum: MAX_LENGTH }
  validates :fall, inclusion: { in: FALLS }
  validates :locale, inclusion: { in: I18n.available_locales.map(&:to_s) }
  validates :written_on, presence: true
  validates :after_date, presence: true, if: :confirmed?

  scope :confirmed, -> { where.not(confirmed_at: nil) }
  scope :waiting, -> { confirmed.where(held_at: nil) }
  scope :unconfirmed, -> { where(confirmed_at: nil) }

  # Those for a fall whose first close past the line came after the last close known when they were confirmed.
  def self.due(fall, entered_on)
    entered_on ? waiting.where(fall: fall, after_date: ...entered_on) : none
  end

  def self.reminder_due(now = Time.current)
    waiting.where("COALESCE(reminded_at, confirmed_at) <= ?", REMINDER_EVERY.before(now))
  end

  def self.from_token(token) = find_by_token_for(:letter, token.to_s)

  def token = generate_token_for(:letter)
  def confirmed? = confirmed_at.present?
  def waiting? = confirmed? && held_at.nil?
  def due?(entered_on) = waiting? && entered_on.present? && after_date < entered_on
  def reminder_due?(now = Time.current) = waiting? && (reminded_at || confirmed_at) <= REMINDER_EVERY.before(now)
end
