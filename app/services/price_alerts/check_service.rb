# frozen_string_literal: true

module PriceAlerts
  # Returns the alerts whose price has just been reached, now switched off (ADR 0030).
  class CheckService
    include Callable

    def call
      alerts = PriceAlert.waiting.includes(:asset).to_a
      follow_splits(alerts)
      active = alerts.select(&:active?)
      prices = LiveQuotes::NewestPricesService.call(active.map(&:asset).uniq)
      active.select { |alert| claim(alert, prices.fetch(alert.asset_id)) }
    end

    private

    # Up to the asset's own last close: before that, its price is still on the old scale.
    def follow_splits(alerts)
      splits = splits_since(alerts.map(&:scale_on).min, alerts.map(&:asset_id).uniq)
      alerts.each do |alert|
        known_until = alert.asset.current_price_date
        splits.fetch(alert.asset_id, []).each do |_, date, ratio|
          alert.rescale!(ratio, on: date) if known_until && date > alert.scale_on && date <= known_until
        end
      end
    end

    # { asset id => [[asset id, date, ratio]] }
    def splits_since(date, asset_ids)
      Assets::Value.splits.where(asset_id: asset_ids, date: date..)
                   .order(:date).pluck(:asset_id, :date, :stock_splits).group_by(&:first)
    end

    def claim(alert, live)
      alert.follow_range!(live)
      alert.claim!(live)
    rescue StandardError => e
      Rails.logger.error("PriceAlerts::CheckService: PriceAlert##{alert.id} failed: #{e.message}")
      Sentry.capture_exception(e, extra: { price_alert_id: alert.id }) if Sentry.initialized?
      false
    end
  end
end
