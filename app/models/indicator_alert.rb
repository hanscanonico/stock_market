# frozen_string_literal: true

class IndicatorAlert < ApplicationRecord
  include Indicators::AlertConditionValidations
  include Indicators::AlertCondition
  include QuotedAssetAlert

  COMPARATORS = Indicators::Comparator.names.freeze

  belongs_to :user
  belongs_to :asset

  enum :comparator, COMPARATORS.index_with { |c| c }, prefix: false, validate: { allow_nil: true }

  # A form without JavaScript sends both sides of the condition, one of them blank.
  normalizes :output, :compare_kind, :compare_output, with: ->(name) { name.presence }

  scope :active, -> { where(active: true) }
  scope :gone_off, -> { where.not(last_triggered_bar_on: nil) }

  validate :asset_still_quoted, on: :create
  validate :below_alert_quota, on: :create
  validate :readable_during_session, if: :during_session?

  validates :repeat, :during_session, inclusion: { in: [true, false] }
  validates :cooldown_hours, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 720 }

  def in_cooldown?
    return false unless last_triggered_at

    Time.current < cooldown_ends_at
  end

  def refusal_to_resume
    asset_still_quoted
    below_alert_quota
    errors.full_messages.to_sentence.presence
  end

  # A form leaves out what its choices don't use. Another condition has never gone off. A paused alert stays paused.
  def change(submitted)
    with_lock do
      left_out = ScreenerCriteria.attribute_names.index_with(nil).merge("params" => {}, "during_session" => false)
      assign_attributes(left_out.merge(submitted.to_h))
      next false unless valid?

      forget_last_time if changed.intersect?(condition.keys)
      save
    end
  end

  def condition = attributes.slice(*ScreenerCriteria.attribute_names)

  # Whether it can go off for its condition on that day's bar, if it is active.
  def due?(bar_date) = !in_cooldown? && !fired_on?(bar_date)

  # Re-checks state under the row lock; false means a concurrent run already claimed or deactivated
  # the alert, it was changed since, or it already fired on this evaluated bar, so callers notify only once.
  def claim_trigger!(answer)
    asked = [condition, during_session]
    with_lock do
      if active? && [condition, during_session] == asked && due?(answer.bar_date)
        now = Time.current
        # update_columns: firing must not be blocked by condition validations (e.g. a removed period).
        update_columns(last_triggered_at: now, last_triggered_bar_on: answer.bar_date,
                       last_value: storable_value(answer.value), active: repeat, updated_at: now)
        true
      else
        false
      end
    end
  end

  private

  def forget_last_time = assign_attributes(last_triggered_at: nil, last_triggered_bar_on: nil, last_value: nil)

  def storable_value(value)
    value if self.class.fits_numeric_column?(:last_value, value)
  end

  # Closes come once a day, so their cooldown counts whole days, rounded up, from the firing date;
  # counted to the second, a run starting a little earlier in the day than the last would skip a day.
  def cooldown_ends_at
    return last_triggered_at + cooldown_hours.hours if during_session?

    (last_triggered_at.to_date + cooldown_hours.fdiv(24).ceil).in_time_zone
  end

  def fired_on?(bar_date)
    last_triggered_bar_on.present? && last_triggered_bar_on >= bar_date
  end

  def readable_during_session
    return errors.add(:base, :needs_the_whole_day) unless reads_days_in_progress?

    errors.add(:base, :needs_the_range) if asset && !readable_in_session_of?(asset)
  end

  def below_alert_quota
    return if user.nil? || Entitlement.alert_quota_left?(user)

    errors.add(:base, :alert_quota_exceeded, limit: Entitlement.active_alert_limit(user))
  end
end
