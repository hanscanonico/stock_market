# frozen_string_literal: true

module RecordDays
  class ShowPage
    attr_reader :stock

    delegate :symbol, :name, :market_name, :new_york?, to: :stock
    delegate :first_date, :last_date, :worst, :best, :worst_day, :best_day, to: :result

    def self.build(symbol:)
      stock = Stock.find(symbol) or raise ActiveRecord::RecordNotFound
      new(stock: stock)
    end

    def initialize(stock:)
      @stock = stock
      raise ActiveRecord::RecordNotFound if result.nil? || worst.empty? || best.empty?
    end

    def sides = { worst: worst, best: best }
    def falls_with_market = worst.count { |day| day.market_change&.negative? }

    def others = Stock::ALL - [stock]

    # The place that the day in progress takes in the tables if it ends at its current price.
    def rank_now(live) = Assets::ExtremesService::Extremes.new(**sides).rank_of(live.change_in_progress)

    private

    def result = @result ||= Assets::RecordDaysService.call(symbol: symbol, market: stock.market, from: stock.from)
  end
end
