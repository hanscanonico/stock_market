# frozen_string_literal: true

class Masthead
  attr_reader :date_label, :market_label

  def initialize(date_label:, market_label: nil)
    @date_label = date_label
    @market_label = market_label
  end

  def self.for(today: Date.current, market: nil)
    new(date_label: I18n.l(today, format: "%-d %b %Y").upcase, market_label: market)
  end
end
