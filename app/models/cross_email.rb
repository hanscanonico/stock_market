# frozen_string_literal: true

# An address without an account that waits for one email, at an index's next golden or death cross (ADR 0047).
class CrossEmail < ApplicationRecord
  SYMBOLS = %w[^GSPC ^NDX ^FCHI].freeze
  UNCONFIRMED_LIFE = 2.days
  CONFIRMED_LIFE = 1.year
  # The campaign of the sign-up link in the email at a cross, which counts the accounts it brings.
  SIGNUP_SOURCE = "cross_email"

  belongs_to :asset

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :email, presence: true, length: { maximum: 254 }, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :email, format: { with: /\A[^@]+@[^@]+\.[a-z][a-z0-9-]+\z/ }
  validates :email, uniqueness: { scope: :asset_id }
  validates :golden, inclusion: { in: [true, false] }
  validates :after_date, presence: true
  validates :locale, inclusion: { in: I18n.available_locales.map(&:to_s) }

  scope :confirmed, -> { where.not(confirmed_at: nil) }
  scope :unconfirmed, -> { where(confirmed_at: nil) }

  def self.from_confirmation_token(token) = find_signed(token, purpose: :confirm_cross_email)
  def self.from_stop_token(token) = find_signed(token, purpose: :stop_cross_email)

  def confirmation_token = signed_id(purpose: :confirm_cross_email, expires_in: UNCONFIRMED_LIFE)
  def stop_token = signed_id(purpose: :stop_cross_email)

  def cross = golden ? :golden : :death
end
