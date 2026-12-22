# frozen_string_literal: true

module Cac40GrossReturn
  # { first day of the month => last close of the month }
  CLOSES = YAML.load_file(Rails.root.join("config/cac_40_gross_return.yml")).flat_map do |year, closes|
    closes.each_with_index.map { |close, i| [Date.new(year, i + 1), close] }
  end.to_h.freeze
end
