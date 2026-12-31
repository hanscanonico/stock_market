# frozen_string_literal: true

module ThenAndNow
  # A visitor's own pair, from the form or its link: one asset and two starting days, in either order.
  class Question
    PARAMS = %i[symbol start other].freeze
    PROBLEMS = %i[incomplete unknown_asset invalid_date future same_day].freeze

    attr_reader :symbol, :start, :other

    def initialize(symbol:, start:, other:)
      @symbol = typed(symbol, 30)
      @start = typed(start, 10)
      @other = typed(other, 10)
    end

    def asked? = [symbol, start, other].any?(&:present?)

    def asset
      return @asset if defined?(@asset)

      @asset = (MarketEvents::IndexPage.find_asset(symbol) unless symbol.blank? || symbol.include?("\0"))
    end

    # The first that applies, or nil once the question can be worked out.
    def problem = PROBLEMS.find { |problem| send(:"#{problem}?") }

    def newer = Start.on(asset.symbol, days.max)
    def older = Start.on(asset.symbol, days.min)

    def to_params = { symbol: asset&.symbol || symbol, start: start, other: other }

    private

    def incomplete? = [symbol, start, other].any?(&:blank?)
    def unknown_asset? = asset.nil?
    def invalid_date? = days.any?(&:nil?)
    def future? = days.any?(&:future?)
    def same_day? = days.uniq.one?

    # An array or a hash in the address is no answer, and is never shown back.
    def typed(value, size) = value.is_a?(String) ? value.strip.first(size) : ""

    def days = @days ||= [start, other].map { |text| parse(text) }

    def parse(text)
      Date.iso8601(text) if text.match?(/\A\d{4}-\d{2}-\d{2}\z/)
    rescue Date::Error
      nil
    end
  end
end
