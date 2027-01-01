# frozen_string_literal: true

# Friends' five picks each, held from the first day's close, beside the S&P 500, a monkey and Claude
# (docs/adr/0069-contests-between-friends.md).
class Contest < ApplicationRecord
  LENGTHS = { "month" => 1, "three_months" => 3, "year" => 12 }.freeze
  NAME_LENGTH = 40
  MAX_PLAYERS = 30
  KEPT_AFTER_END = 90.days
  FIRST_DAYS = 10
  # The first day offered leaves time to send the link; an earlier one may be chosen until an hour before its open.
  DEFAULT_NOTICE = 12.hours
  LEAST_NOTICE = 1.hour

  self.filter_attributes += %i[name]

  belongs_to :next_contest, class_name: "Contest", optional: true
  has_many :players, -> { order(:id) }, class_name: "ContestPlayer", dependent: :delete_all, inverse_of: :contest

  has_secure_token :join_secret
  has_secure_token :organiser_secret
  # Tied to secrets of the row, so that a link dies with its contest even if a restored backup gives its id again.
  generates_token_for(:join) { join_secret }
  generates_token_for(:organiser) { organiser_secret }

  normalizes :name, with: ->(name) { PlainName.clean(name) }

  validates :name, presence: true, length: { maximum: NAME_LENGTH }
  validates :months, inclusion: { in: LENGTHS.values }
  validates :locale, inclusion: { in: I18n.available_locales.map(&:to_s) }
  validates :starts_on, :ends_on, presence: true
  validate :name_without_link
  validate :first_day_offered, on: :create

  before_validation :set_ends_on

  def self.from_join_token(token) = find_by_token_for(:join, token.to_s)
  def self.from_organiser_token(token) = find_by_token_for(:organiser, token.to_s)

  # The sessions a new contest may start on, soonest first.
  def self.first_days(now = Time.current)
    (now.in_time_zone(NewYorkSession.zone).to_date..).lazy
                                                     .select { NewYorkSession.trading_day?(it) }
                                                     .reject { NewYorkSession.new(it).opens_at < now + LEAST_NOTICE }
                                                     .first(FIRST_DAYS)
  end

  def self.default_first_day(now = Time.current)
    first_days(now).find { NewYorkSession.new(it).opens_at >= now + DEFAULT_NOTICE }
  end

  # The last session before the same day +months+ later.
  def self.last_day(starts_on, months)
    NewYorkSession.last_trading_day((starts_on >> months) - 1)
  end

  def join_token = generate_token_for(:join)
  def organiser_token = generate_token_for(:organiser)
  def length = LENGTHS.key(months)
  def locks_at = NewYorkSession.new(starts_on).opens_at
  def locked?(now = Time.current) = now >= locks_at
  def full? = players.size >= MAX_PLAYERS
  def new_organiser_link! = regenerate_organiser_secret
  def new_join_link! = regenerate_join_secret

  private

  def set_ends_on
    self.ends_on = self.class.last_day(starts_on, months) if starts_on && LENGTHS.value?(months)
  end

  def name_without_link
    errors.add(:name, :link) if PlainName.link?(name)
  end

  def first_day_offered
    errors.add(:starts_on, :inclusion) if starts_on && self.class.first_days.exclude?(starts_on)
  end
end
