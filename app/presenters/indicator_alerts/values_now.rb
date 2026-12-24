# frozen_string_literal: true

module IndicatorAlerts
  # Where the series of each alert would stand if the day ended at the current price.
  class ValuesNow
    # +list+ is a LiveQuotes::PriceList that holds the assets of the alerts.
    def self.build(alerts:, list:) = new(alerts, list)

    def initialize(alerts, list)
      days = alerts.map(&:asset).uniq.to_h { |asset| [asset.id, day_in_progress(list.price_of(asset))] }.compact
      @alerts = alerts.select { |alert| days.key?(alert.asset_id) && alert.indicator_specs.all?(&:price_alone?) }
      @values = CurrentValues.build(alerts: @alerts, newest: days)
    end

    def for(alert) = (@values.for(alert) if @alerts.include?(alert))

    private

    def day_in_progress(live)
      return unless live&.ahead_of_closes?

      Assets::Value::Bar.new(date: live.date, close: Assets::Value.type_for_attribute(:close).cast(live.price))
    end
  end
end
