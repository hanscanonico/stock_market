# frozen_string_literal: true

module IndicatorAlerts
  # The alerts that just went off, each with its values on the day that set it off.
  class FiredEmail
    SYMBOLS_IN_SUBJECT = 3
    Item = Data.define(:alert, :values) do
      delegate :asset, to: :alert
      def finished? = !alert.repeat? && !alert.active?
    end

    def self.build(alerts:) = new(alerts)

    def initialize(alerts)
      @alerts = alerts
    end

    def items
      @items ||= @alerts.map do |alert|
        Item.new(alert: alert, values: values_on(alert.last_triggered_bar_on).for(alert))
      end
    end

    def count = @alerts.size

    # "KO, NVDA, PEP…"
    def symbols
      symbols = @alerts.map { |alert| alert.asset.symbol }.uniq
      "#{symbols.first(SYMBOLS_IN_SUBJECT).join(', ')}#{'…' if symbols.size > SYMBOLS_IN_SUBJECT}"
    end

    private

    def values_on(day)
      @values_on ||= {}
      @values_on[day] ||= CurrentValues.build(alerts: @alerts.select { |alert| alert.last_triggered_bar_on == day },
                                              as_of: day, with_price: true)
    end
  end
end
