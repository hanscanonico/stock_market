# frozen_string_literal: true

module PriceAlerts
  # Returns the alerts whose price has just been reached, now switched off (ADR 0030).
  class CheckService
    include Callable

    def call
      follow_splits
      alerts = PriceAlert.active.includes(:user, :asset).to_a
      prices = newest_prices(alerts.map(&:asset).uniq)
      alerts.select { |alert| claim(alert, prices.fetch(alert.asset_id)) }
    end

    private

    def follow_splits
      splits = PriceAlert.waiting.joins(asset: :asset_values).where("asset_values.date > price_alerts.scale_on")
                         .where.not(asset_values: { stock_splits: [0, 1] }).order("asset_values.date")
                         .pluck(:id, "asset_values.stock_splits", "asset_values.date").group_by(&:first)
      PriceAlert.where(id: splits.keys).find_each do |alert|
        splits.fetch(alert.id).each { |_id, ratio, date| alert.rescale!(ratio, on: date) }
      end
    end

    # { asset id => LiveQuotes::InstrumentPrice }
    def newest_prices(assets)
      stale = read(assets).values.select(&:stale?).map { |live| live.asset.symbol }
      RefreshLiveQuotesJob.perform_now(stale) if LiveQuotes::Board.expected?(*stale)
      read(assets)
    end

    def read(assets)
      quotes = LiveQuotes::Board.read(assets.map(&:symbol))
      assets.to_h { |asset| [asset.id, LiveQuotes::InstrumentPrice.new(asset: asset, quote: quotes[asset.symbol])] }
    end

    def claim(alert, live)
      alert.claim!(live)
    rescue StandardError => e
      Rails.logger.error("PriceAlerts::CheckService: PriceAlert##{alert.id} failed: #{e.message}")
      Sentry.capture_exception(e, extra: { price_alert_id: alert.id }) if Sentry.initialized?
      false
    end
  end
end
