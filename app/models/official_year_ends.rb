# frozen_string_literal: true

module OfficialYearEnds
  CLOSES = YAML.load_file(Rails.root.join("config/official_year_ends.yml"), permitted_classes: [Date]).freeze

  # { date => close }
  def self.closes(symbol) = CLOSES.fetch(symbol, {})

  # { year => [date, close] }
  def self.for(symbol) = closes(symbol).to_h { |date, close| [date.year, [date, close]] }
end
