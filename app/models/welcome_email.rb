# frozen_string_literal: true

# A step of the emails of a new member's first two weeks, sent on its day or the next (ADR 0039).
WelcomeEmail = Data.define(:step, :day) do
  # The day after the last step's own.
  def self.last_day = self::STEPS.last.day + 1

  def due_on?(days) = days.between?(day, day + 1)

  def done_by?(user)
    case step
    when :first_alert then user.indicator_alerts.exists? || user.price_alerts.exists?
    when :watchlist then user.watchlist_items.exists?
    when :saved_screen then user.saved_screeners.exists?
    when :pro then Entitlement.active_alert_limit(user).nil?
    end
  end
end

# At least two days apart, so that two windows never share a day.
WelcomeEmail::STEPS = [
  WelcomeEmail.new(step: :first_alert, day: 1), WelcomeEmail.new(step: :watchlist, day: 4),
  WelcomeEmail.new(step: :saved_screen, day: 8), WelcomeEmail.new(step: :pro, day: 13)
].freeze
