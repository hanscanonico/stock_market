# frozen_string_literal: true

module RecordDays
  class ShowPage
    MARKET_NAMES = { "^GSPC" => "S&P 500", "^FCHI" => "CAC 40" }.freeze

    attr_reader :stock

    delegate :symbol, :name, :new_york?, to: :stock
    delegate :first_date, :last_date, :worst, :best, to: :result

    def self.build(symbol:)
      stock = Stock.find(symbol) or raise ActiveRecord::RecordNotFound
      new(stock: stock)
    end

    def initialize(stock:)
      @stock = stock
      raise ActiveRecord::RecordNotFound if result.nil? || worst.empty? || best.empty?
    end

    def market = MARKET_NAMES.fetch(stock.market)
    def sides = { worst: worst, best: best }
    def falls_with_market = worst.count { |day| day.market_change&.negative? }

    # Of the past 12 months.
    def worst_day = result.past_year.worst.first
    def best_day = result.past_year.best.first

    def others = Stock::ALL - [stock]

    private

    def result = @result ||= Assets::RecordDaysService.call(symbol: symbol, market: stock.market, from: stock.from)
  end
end
