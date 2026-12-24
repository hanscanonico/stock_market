# frozen_string_literal: true

module IndicatorAlerts
  # Where the series of each alert would stand if the day ended at the current price.
  class ValuesNow
    # +list+ is a LiveQuotes::PriceList that holds the assets of the alerts.
    def self.build(alerts:, list:) = new(alerts, list)

    def initialize(alerts, list)
      days = alerts.map(&:asset).uniq.to_h { |asset| [asset.id, list.price_of(asset)&.day_in_progress] }.compact
      @alerts = alerts.select { |alert| days[alert.asset_id]&.then { alert.readable_from?(it) } }
      @values = CurrentValues.build(alerts: @alerts, newest: days)
    end

    def for(alert) = (@values.for(alert) if @alerts.include?(alert))
  end
end
