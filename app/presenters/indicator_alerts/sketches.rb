# frozen_string_literal: true

module IndicatorAlerts
  # The sketch of each alert of a list, on a price or on an indicator, from bars read together.
  class Sketches
    DAYS = Indicators::DailyReadingsService::MOST_DAYS
    PRICE = CurrentValues::PRICE

    # +list+ is a LiveQuotes::PriceList that holds the assets of the alerts.
    def initialize(alerts, list)
      @alerts = alerts
      @list = list
    end

    # Nil without closes enough, or for an asset whose prices are old.
    def of(alert)
      return unless alert.asset.recently_priced?

      alert.is_a?(PriceAlert) ? of_price(alert) : of_indicator(alert)
    end

    private

    # Up to the price that the distance still to go is counted from. Splits don't change the price of an alert gone off.
    def of_price(alert)
      closes = values(PRICE, alert).merge([@list.price_of(alert.asset).newest_close].to_h)
      sketch([closes], level: (alert.price unless alert.reached?), priced: true, marked_on: alert.reached_on)
    end

    def of_indicator(alert)
      price, others = alert.indicator_specs.partition { |spec| spec.kind == PRICE.kind }
      sketch([*price, *others].map { |spec| values(spec, alert) }, level: alert.threshold, priced: price.any?)
    end

    def sketch(series, **) = (Sketch.new(series, **) if series.map(&:size).min >= ConditionChart::FEWEST_CLOSES)

    # { date => value } of the past year.
    def values(spec, alert)
      bars = bars_by_asset.fetch(alert.asset_id, [])
      since = bars.last&.date&.prev_year
      bars.map(&:date).zip(spec.series(bars)).select { |date, value| value && date > since }.to_h
    end

    def bars_by_asset
      @bars_by_asset ||= Assets::Value.trailing_by_asset(@alerts.map(&:asset_id).uniq, DAYS + most_needed)
    end

    def most_needed
      @alerts.grep(IndicatorAlert).map { |alert| Indicators::ConditionEvaluationService.rows_needed(alert) }.max.to_i
    end
  end
end
