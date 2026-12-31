# frozen_string_literal: true

module SymbolsNames
  module MisfiledBars
    RANGES = YAML.load_file(Rails.root.join("config/symbols/misfiled_bars.yml"), permitted_classes: [Date])
                 .transform_values { |ranges| Array.wrap(ranges).map { |days| days["from"]..days["through"] } }.freeze

    def self.include?(symbol, date)
      RANGES.key?(symbol) && RANGES[symbol].any? { |days| days.cover?(date) }
    end
  end
end
