# frozen_string_literal: true

module IndicatorAlerts
  class ConditionChart
    WIDTH = LiveQuotes::DayChart::WIDTH
    HEIGHT = LiveQuotes::DayChart::HEIGHT
    FEWEST_CLOSES = 20
    # A share of the price: its box never covers less, so that a calm year looks calm.
    LEAST_RANGE = 0.02
    PRICE = CurrentValues::PRICE

    Line = Data.define(:role, :spec, :points)
    Pane = Data.define(:lines, :level, :extremes) { def priced? = lines.first.role == :price }
    # Of days in a row that met the condition: one alone has no width.
    Run = Data.define(:from, :width) { def stretch? = width.positive? }
    Day = Data.define(:date, :across, :close, :sides, :met)

    attr_reader :asset, :threshold

    def initialize(asset:, specs:, threshold:, met_on:)
      @asset = asset
      @watched, @compared = specs
      @threshold = threshold
      @met_on = met_on.to_set
    end

    def drawable? = dates.size >= FEWEST_CLOSES

    # An indicator with a scale of its own stands under the price, together with what it is compared with.
    def panes
      return [pane({ price: PRICE, **indicators }, level: threshold)] if sides.each_value.none?(&:paned?)

      [pane({ price: PRICE }), (pane(sides, level: threshold) if computed?)].compact
    end

    def runs = @runs ||= find_runs
    def stretches? = runs.any?(&:stretch?)

    def days
      @days ||= dates.each_with_index.map do |date, index|
        Day.new(date: date, across: (across(index) * 100 / WIDTH).round(1), close: values_of(PRICE)[date],
                sides: indicators.each_value.index_with { |spec| values_of(spec)[date] }, met: met?(index))
      end
    end

    private

    def find_runs
      met = dates.each_index.select { |index| met?(index) }
      met.slice_when { |before, after| after > before + 1 }.map do |indexes|
        from, to = indexes.minmax.map { |index| across(index) }
        Run.new(from: from, width: (to - from).round(1))
      end
    end

    # An asset may have fewer closes than its indicator needs.
    def computed? = sides.each_value.any? { |spec| values_of(spec).values.any? }

    def sides = @sides ||= { watched: @watched, compared: @compared }.compact
    def indicators = @indicators ||= sides.reject { |_, spec| spec.kind == PRICE.kind }
    def dates = @dates ||= values_of(PRICE).keys
    def met?(index) = @met_on.include?(dates[index])

    # { date => value }
    def values_of(spec)
      @values ||= {}
      @values[spec] ||= Indicators::DailyReadingsService.call(asset: asset, spec: spec)
                                                        .transform_values { |_, value| value&.to_f }
    end

    def pane(specs, level: nil)
      values = [*specs.each_value.flat_map { |spec| values_of(spec).values }, level&.to_f].compact
      scale = Charts::Scale.new(values, least: least_range(specs), height: HEIGHT)
      lines = specs.map { |role, spec| Line.new(role: role, spec: spec, points: points(spec, scale)) }
      Pane.new(lines: lines, level: level && scale.height_of(level.to_f), extremes: values.minmax)
    end

    def least_range(specs) = specs.key?(:price) ? values_of(PRICE).values.last.abs * LEAST_RANGE : 0

    def points(spec, scale)
      heights = dates.map { |date| values_of(spec)[date]&.then { |value| scale.height_of(value) } }
      heights.each_with_index.filter_map { |height, index| "#{across(index)},#{height}" if height }.join(" ")
    end

    def across(index) = (index * WIDTH / (dates.size - 1).to_f).round(1)
  end
end
