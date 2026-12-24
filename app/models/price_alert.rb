# frozen_string_literal: true

# A price a user waits for. It goes off once (ADR 0030).
class PriceAlert < ApplicationRecord
  include QuotedAssetAlert

  belongs_to :user
  belongs_to :asset

  enum :direction, { rise: "rise", fall: "fall" }

  scope :active, -> { where(active: true) }
  scope :waiting, -> { where(reached_on: nil) }
  scope :to_announce, -> { where.not(reached_on: nil).where(notified_at: nil) }
  scope :newest_first, -> { order(active: :desc, created_at: :desc, id: :desc) }

  validates :price, numericality: { greater_than: 0 }
  validate :price_fits_column
  validate :asset_still_quoted, if: :starting?
  validate :somewhere_to_go, if: :starting?
  validate :below_alert_quota, if: :starting?

  # +live+ is the asset's LiveQuotes::InstrumentPrice. A price above it waits for a rise, one below for a fall.
  def arm(live)
    from = live&.price
    direction = (price > from ? "rise" : "fall") if price && from && price != from
    assign_attributes(active: true, armed_at: Time.current, direction: direction, closes_from: next_close_on(live))
    self.scale_on ||= live&.date
  end

  def reached? = reached_on.present?

  def reached_by?(live)
    return false unless live.price && since_armed?(live)

    rise? ? live.price >= price : live.price <= price
  end

  # Read again under the row lock, so overlapping runs can't claim it twice.
  def claim!(live)
    return false unless reached_by?(live)

    with_lock do
      active? && reached_by?(live) &&
        update_columns(active: false, **reached_attributes(live), updated_at: Time.current)
    end
  end

  # Read again under the row lock, so overlapping runs divide the price once.
  def rescale!(ratio, on:)
    with_lock do
      update_columns(price: price / ratio, scale_on: on, updated_at: Time.current) if scale_on < on
    end
  end

  private

  def starting? = active? && (new_record? || active_changed?)

  def reached_attributes(live)
    moment = live.quoted? ? { reached_at: live.local_time, reached_zone: live.zone } : {}
    { reached_price: live.price, reached_on: live.date, **moment }
  end

  # Neither a price from before the alert, nor one on another scale on the day of a split.
  def since_armed?(live)
    return live.ahead_of_closes? && live.local_time > armed_at if live.quoted?

    live.date.present? && live.date >= closes_from
  end

  # The close of a session says something new only to somebody who typed a price during it.
  def next_close_on(live)
    return if live&.date.nil?

    live.moving? ? live.date : live.date + 1
  end

  def price_fits_column
    errors.add(:price, :invalid) unless price.nil? || self.class.fits_numeric_column?(:price, price)
  end

  def somewhere_to_go
    errors.add(:base, :already_there) if price&.positive? && [direction, scale_on].any?(&:nil?)
  end

  def below_alert_quota
    return if user.nil? || Entitlement.alert_quota_left?(user)

    errors.add(:base, :alert_quota_exceeded, limit: Entitlement.active_alert_limit(user))
  end
end
