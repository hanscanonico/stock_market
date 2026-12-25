# frozen_string_literal: true

module IndicatorAlerts
  # What the alert being filled in amounts to on the asset chosen: where it stands, and how often it goes off.
  class Preview
    SERIES = %i[indicator_kind output period compare_kind compare_output compare_period].freeze

    attr_reader :list, :alert

    def self.build(alert) = new(alert)

    def initialize(alert)
      @condition = ScreenerCriteria.new(alert.attributes.slice(*ScreenerCriteria.attribute_names))
      @complete = @condition.valid?
      @alert = IndicatorAlert.new(@condition.attributes.merge(asset: alert.asset))
      @list = LiveQuotes::PriceList.new([alert.asset].compact, extended_hours: false)
    end

    def live = list.prices.first

    def values = (CurrentValues.build(alerts: [alert]).for(alert) if readable?)

    # Nil unless the price is ahead of the last close.
    def values_now = (ValuesNow.build(alerts: [alert], list: list).for(alert) if readable?)

    def past_year
      return unless live && @complete

      @past_year ||= PastYearService.call(condition: @condition, asset: alert.asset)
    end

    # A level can hold for months: such an alert would go off at once.
    def holds_already? = !@condition.crosses? && past_year&.holds

    private

    def readable?
      live && @condition.indicator_kind.present? && @condition.errors.attribute_names.none? { SERIES.include?(it) }
    end
  end
end
