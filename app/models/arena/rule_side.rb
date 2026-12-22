# frozen_string_literal: true

module Arena
  # "RSI(14) is below 30": what a rule measures, and on which side of which line it wants it.
  RuleSide = Data.define(:measure, :above, :line) do
    def self.of(config)
      left = config.values_at("indicator_kind", "period", "output")
      right = config["threshold"] || config.values_at("compare_kind", "compare_period", "compare_output")
      above = config["comparator"].end_with?("above")
      return new(measure: left, above: above, line: right) unless config["compare_kind"] == "price"

      new(measure: "price", above: !above, line: left)
    end

    # Whether the two can never hold on the same close: opposite sides of a line, or of two that never swap places.
    def excludes?(other)
      return false unless measure == other.measure && above != other.above

      upper, lower = above ? [line, other.line] : [other.line, line]
      upper == lower || over?(upper, lower)
    end

    private

    def over?(line, other)
      return line > other if [line, other].all?(Numeric)
      return false unless [line, other].all?(Array) && line.first(2) == other.first(2)

      places = [line, other].map { |series| Arena::RuleSide::BANDS.index(series.last) }
      places.all? && places.first < places.last
    end
  end

  RuleSide::BANDS = %w[upper middle lower].freeze
end
