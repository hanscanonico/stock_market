# frozen_string_literal: true

module SymbolsNames
  module MisfiledBars
    RANGES = YAML.load_file(Rails.root.join("config/symbols/misfiled_bars.yml"), permitted_classes: [Date])
                 .transform_values { |days| days["from"]..days["through"] }.freeze

    def self.include?(symbol, date)
      RANGES.key?(symbol) && RANGES[symbol].cover?(date)
    end
  end
end
