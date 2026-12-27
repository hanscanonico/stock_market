# frozen_string_literal: true

# A price a user waits for. It goes off once (ADR 0030).
class PriceAlert < ApplicationRecord
  include QuotedAssetAlert

  belongs_to :user
  belongs_to :asset

  enum :direction, { rise: "rise", fall: "fall" }

  scope :waiting, -> { where(reached_on: nil) }
  scope :gone_off, -> { where.not(reached_on: nil) }
  scope :to_announce, -> { gone_off.where(notified_at: nil) }
  scope :newest_first, -> { order(active: :desc, created_at: :desc, id: :desc) }

  validates :price, numericality: { greater_than: 0 }
  validate :price_fits_column
  validate :asset_still_quoted, if: :aimed?
  validate :somewhere_to_go, if: :aimed?
  validate :below_alert_quota, if: :starting?

  def status
    return :reached if reached?

    active? ? :active : :paused
  end

  # +live+ is the asset's LiveQuotes::InstrumentPrice. A price above it waits for a rise, one below for a fall.
  def arm(live)
    self.direction = direction_from(live&.price)
    assign_attributes(active: true, armed_at: Time.current, closes_from: next_close_on(live), range_short_on: nil)
    self.scale_on ||= live&.date
  end

  # Read again under the row lock, as are all changes: a check or another tab may have been there first.
  # Without a +direction+, it takes the one from the current price.
  def resume(live, direction: nil)
    with_lock do
      next if reached?

      self.paused_by_plan = false
      arm(live)
      self.direction = direction if direction
      save
    end
  end

  # Waited for from now on, and typed on today's scale. A paused alert stays paused.
  def change_price(typed, live)
    with_lock do
      next if reached?

      self.price = typed
      wait_anew(live) if price_changed?
      save
    end
  end

  def reached? = reached_on.present?

  # From the current price, in percent, or in points for a rate. Nil if there is nothing left to go, or no telling.
  def change_to_go(live)
    return if reached? || asset.retired? || live.price.nil? || !same_scale?(live) || beyond?(live.price)
    return price - live.price if asset.rate?

    ((price / live.price) - 1) * 100 if live.price.positive?
  end

  def reached_by?(live)
    return false unless live.price && since_armed?(live)

    beyond?(live.price) || (range_after_alert?(live) && touched_in?(live))
  end

  # Read again under the row lock, so overlapping runs can't claim it twice.
  def claim!(live)
    return false unless reached_by?(live)

    with_lock do
      active? && reached_by?(live) &&
        update_columns(active: false, **reached_attributes(live), updated_at: Time.current)
    end
  end

  # Notes that the session under way as the alert was set hadn't been at the price by a check made since.
  def follow_range!(live)
    return unless range_to_follow?(live)

    with_lock { update_columns(range_short_on: live.date) if range_to_follow?(live) }
  end

  # Read again under the row lock, so overlapping runs divide the price once.
  def rescale!(ratio, on:)
    with_lock do
      update_columns(price: price / ratio, scale_on: on, updated_at: Time.current) if scale_on < on
    end
  end

  private

  def wait_anew(live)
    was_active = active?
    self.scale_on = nil
    arm(live)
    self.active = was_active
  end

  def starting? = active? && (new_record? || active_changed?)
  def aimed? = starting? || (persisted? && price_changed?)

  def direction_from(current)
    (price > current ? "rise" : "fall") if price && current && price != current
  end

  def reached_attributes(live)
    moment = live.quoted? ? { reached_at: live.local_time, reached_zone: live.zone } : {}
    still = beyond?(live.price)
    { reached_price: still ? live.price : farthest_in(live), price_at_check: (live.price unless still),
      reached_on: live.date, **moment }
  end

  def beyond?(value) = rise? ? value >= price : value <= price

  def range_after_alert?(live) = live.opened_after?(armed_at) || range_short_on == live.date

  def range_to_follow?(live)
    active? && live.low_and_high && since_armed?(live) && !range_after_alert?(live) && !touched_in?(live)
  end

  def touched_in?(live) = farthest_in(live).present? && beyond?(farthest_in(live))
  def farthest_in(live) = rise? ? live.low_and_high&.last : live.low_and_high&.first

  # Neither a price from before the alert, nor one on another scale on the day of a split.
  def since_armed?(live)
    return same_scale?(live) && live.local_time > armed_at if live.quoted?

    live.date.present? && live.date >= closes_from
  end

  def same_scale?(live) = !live.quoted? || live.ahead_of_closes?

  # The close of a session says something new only to somebody who typed a price during it.
  def next_close_on(live)
    return if live&.date.nil?

    live.moving? ? live.date : live.date + 1
  end

  def price_fits_column
    errors.add(:price, :invalid) unless price.nil? || self.class.fits_numeric_column?(:price, price)
  end

  def somewhere_to_go
    errors.add(:price, :already_there) if price&.positive? && [direction, scale_on].any?(&:nil?)
  end

  def below_alert_quota
    return if user.nil? || Entitlement.alert_quota_left?(user)

    errors.add(:base, :alert_quota_exceeded, count: Entitlement.active_alert_limit(user))
  end
end
