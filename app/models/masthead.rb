# frozen_string_literal: true

# Editorial masthead value object — computed from a date + optional market label.
class Masthead
  FOUNDING_YEAR = 2023

  attr_reader :volume_roman, :issue_number, :date_label, :market_label

  def initialize(volume_roman:, issue_number:, date_label:, market_label: nil)
    @volume_roman  = volume_roman
    @issue_number  = issue_number
    @date_label    = date_label
    @market_label  = market_label
  end

  def self.for(today: Date.current, market: nil)
    new(
      volume_roman: RomanNumeral.from_integer(today.year - FOUNDING_YEAR),
      issue_number: today.yday,
      date_label: today.strftime("%d %b %Y").upcase,
      market_label: market
    )
  end
end
