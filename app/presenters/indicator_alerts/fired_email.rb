# frozen_string_literal: true

module IndicatorAlerts
  # The alerts that just went off, each with its values on the day that set it off.
  class FiredEmail
    SYMBOLS_IN_SUBJECT = 3
    Item = Data.define(:alert, :values, :price) do
      delegate :asset, to: :alert
      def finished? = !alert.repeat? && !alert.active?
    end

    def self.build(alerts:, prices: []) = new(alerts, prices)

    def initialize(alerts, prices)
      @alerts = alerts
      @prices = prices.index_by { |price| price[:asset_id] }
    end

    def items
      @items ||= @alerts.map do |alert|
        values = values_on(alert.last_triggered_bar_on).for(alert)
        Item.new(alert: alert, values: values, price: @prices[alert.asset_id])
      end
    end

    def count = @alerts.size
    def in_session? = @prices.any?

    # "KO, NVDA, PEP…"
    def symbols
      symbols = @alerts.map { |alert| alert.asset.symbol }.uniq
      "#{symbols.first(SYMBOLS_IN_SUBJECT).join(', ')}#{'…' if symbols.size > SYMBOLS_IN_SUBJECT}"
    end

    private

    def values_on(day)
      @values_on ||= {}
      @values_on[day] ||= CurrentValues.build(alerts: @alerts.select { |alert| alert.last_triggered_bar_on == day },
                                              as_of: day, with_price: !in_session?, newest: days_in_progress)
    end

    def days_in_progress
      @prices.transform_values do |price|
        Assets::Value.bar_ending_at(price[:price], on: price[:at].to_date, **price.slice(:low, :high, :close_before))
      end
    end
  end
end
