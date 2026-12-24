# frozen_string_literal: true

module PriceAlerts
  # Returns the alerts whose price has just been reached, now switched off (ADR 0030).
  class CheckService
    include Callable

    # Symbols a run: five requests, out of the 20 a minute that all lists share.
    MOST = 100

    def call
      alerts = PriceAlert.waiting.includes(:asset).to_a
      follow_splits(alerts)
      active = alerts.select(&:active?)
      prices = newest_prices(active.map(&:asset).uniq)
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
      Assets::Value.where(asset_id: asset_ids, date: date..).where.not(stock_splits: [0, 1])
                   .order(:date).pluck(:asset_id, :date, :stock_splits).group_by(&:first)
    end

    # { asset id => LiveQuotes::InstrumentPrice }
    def newest_prices(assets)
      symbols = assets.map(&:symbol)
      refresh(symbols)
      quotes = LiveQuotes::Board.read(symbols)
      assets.to_h { |asset| [asset.id, LiveQuotes::InstrumentPrice.new(asset: asset, quote: quotes[asset.symbol])] }
    end

    # Those longest without a price first, so that each one has its turn.
    def refresh(symbols)
      quotes = LiveQuotes::Board.read(symbols)
      wanted = symbols.select { |symbol| quotes[symbol] ? quotes[symbol].stale?(Time.current) : LiveQuotes::Board.expected?(symbol) }
      oldest = wanted.sort_by { |symbol| quotes[symbol]&.fetched_at.to_f }.first(MOST)
      RefreshLiveQuotesJob.perform_now(oldest) if LiveQuotes::Board.expected?(*oldest)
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
