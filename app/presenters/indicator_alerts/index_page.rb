# frozen_string_literal: true

module IndicatorAlerts
  # A member's alerts, on prices and on indicators, with where each of them stands.
  class IndexPage
    attr_reader :indicator_alerts, :price_alerts, :list, :follows

    def self.build(user:, indicator_alerts:) = new(user, indicator_alerts)

    # +indicator_alerts+ are those of one page.
    def initialize(user, indicator_alerts)
      @indicator_alerts = indicator_alerts
      @price_alerts = user.price_alerts.includes(:asset).newest_first
      @list = LiveQuotes::PriceList.new([*@price_alerts, *indicator_alerts].map(&:asset).uniq, extended_hours: false)
      @follows = user.arena_follows.current
    end

    def current_values = @current_values ||= CurrentValues.build(alerts: indicator_alerts)
    def values_now = @values_now ||= ValuesNow.build(alerts: indicator_alerts, list: list)
    def sketches = @sketches ||= Sketches.new([*price_alerts, *indicator_alerts], list)

    def examples = @examples ||= StockAlerts::ShowPage.build

    # It stands above the alerts on indicators: not for a member who has some.
    def price_example = (examples.price_example if price_alerts.empty? && indicator_alerts.empty?)
  end
end
