# frozen_string_literal: true

module SymbolsNames
  module Successors
    SYMBOLS = YAML.load_file(Rails.root.join("config/symbols/successors.yml")).freeze

    def self.current(symbol)
      SYMBOLS.fetch(symbol, symbol)
    end
  end
end
