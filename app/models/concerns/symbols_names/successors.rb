# frozen_string_literal: true

module SymbolsNames
  module Successors
    # Data lives in config/symbols/successors.yml; loaded at boot.
    SYMBOLS = YAML.load_file(Rails.root.join("config/symbols/successors.yml")).freeze
  end
end
