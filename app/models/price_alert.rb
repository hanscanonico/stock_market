# frozen_string_literal: true

# A price a user waits for. It goes off once (ADR 0030).
class PriceAlert < ApplicationRecord
  belongs_to :user
  belongs_to :asset

  enum :direction, { rise: "rise", fall: "fall" }

  scope :active, -> { where(active: true) }
  scope :waiting, -> { where(reached_on: nil) }
  scope :newest_first, -> { order(active: :desc, created_at: :desc, id: :desc) }

  validates :price, numericality: { greater_than: 0 }
  validate :price_fits_column
  validate :somewhere_to_go, if: :starting?
  validate :below_alert_quota, if: :starting?

  # +live+ is the asset's LiveQuotes::InstrumentPrice. A price above it waits for a rise, one below for a fall.
  def arm(live)
    from = live&.price
    direction = (price > from ? "rise" : "fall") if price && from && price != from
    assign_attributes(active: true, armed_at: Time.current, scale_on: live&.date, direction: direction)
  end

  def reached? = reached_on.present?

  def reached_by?(live)
    return false unless live.price && since_armed?(live)

    rise? ? live.price >= price : live.price <= price
  end

  # Re-checked under the row lock, so overlapping runs can't send two emails.
  def claim!(live)
    return false unless reached_by?(live)

    with_lock { active? && update_columns(active: false, **reached_attributes(live), updated_at: Time.current) }
  end

  # The price was typed beside one of +scale_on+: each later split divides it once.
  def rescale!(ratio, on:)
    update_columns(price: price / ratio, scale_on: on, updated_at: Time.current)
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

    live.date.present? && live.date >= armed_at.to_date
  end

  def price_fits_column
    errors.add(:price, :invalid) unless price.nil? || self.class.fits_numeric_column?(:price, price)
  end

  def somewhere_to_go
    errors.add(:base, :already_there) if direction.nil? && price&.positive?
  end

  def below_alert_quota
    return if user.nil? || Entitlement.alert_quota_left?(user)

    errors.add(:base, :alert_quota_exceeded, limit: Entitlement.active_alert_limit(user))
  end
end
