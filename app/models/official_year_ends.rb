# frozen_string_literal: true

module OfficialYearEnds
  CLOSES = YAML.load_file(Rails.root.join("config/official_year_ends.yml"), permitted_classes: [Date]).freeze

  # { year => [date, close] }
  def self.for(symbol)
    CLOSES.fetch(symbol, {}).to_h { |date, close| [date.year, [date, close]] }
  end
end
