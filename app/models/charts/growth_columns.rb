# frozen_string_literal: true

module Charts
  # Changes in %, each a column on a logarithmic scale: a year at +1,000% leaves the others readable, and a fall of 50%
  # is as tall as the rise of 100% that makes up for it.
  class GrowthColumns < Columns
    LEVEL_DIGITS = [1, 2, 3, 5].freeze
    # Next to a total loss, which has no place on this scale.
    DEEP_FALLS = [-80, -90, -95, -99].freeze
    CLOSEST_LEVELS = 14

    def self.fit?(changes) = changes.all? { |change| change.finite? && change > -100 }

    def levels
      @levels ||= [*spaced(falls).reverse, 0, *spaced(rises)].map do |change|
        Level.new(value: change, height: place(change))
      end
    end

    def precision
      smallest = levels.map { |level| level.value.abs }.reject(&:zero?).min
      smallest ? [-Math.log10(smallest).floor, 0].max : 0
    end

    private

    def rows = @rows ||= values.values.map { |change,| [*[growth(change), 0].minmax, nil] }
    def growth(change) = Math.log(1 + (change / 100.0))
    def place(change) = scale.height_of(growth(change))

    # From zero outwards, those that leave room for the text of the one before.
    def spaced(changes)
      last = place(0)
      changes.select { |change| (place(change) - last).abs >= CLOSEST_LEVELS && last = place(change) }
    end

    def rises = round_changes.select { |change| change <= highest }
    def falls = [*round_changes.grep(..50).map(&:-@), *DEEP_FALLS].select { |change| change >= lowest }
    def round_changes = (-2..5).flat_map { |power| LEVEL_DIGITS.map { |digit| digit * (10**power) } }
    def highest = values.values.map(&:first).max
    def lowest = values.values.map(&:first).min
  end
end
