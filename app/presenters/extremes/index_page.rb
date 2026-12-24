# frozen_string_literal: true

module Extremes
  class IndexPage
    STUDY = "extremes"

    # The day it went from 90 stocks to 500.
    SP500_FROM = Date.new(1957, 3, 4)

    Index = Data.define(:name, :symbol, :result) do
      delegate :first_date, :last_date, :periods, :rebounds, to: :result

      def worst_day = result.past_year.worst.first
      def best_day = result.past_year.best.first

      # The place that the day in progress takes in the list of days if it ends at its current price: [:worst, 4].
      def rank_now(live)
        change = live.change_in_progress
        return if change.nil? || change.zero?

        side = change.negative? ? :worst : :best
        rank = periods[:day].public_send(side).count { |day| day.change.abs >= change.abs } + 1
        [side, rank] if rank <= Assets::ExtremesService::KEPT
      end
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def indexes
      @indexes ||= (@locale == :fr ? [cac40, sp500] : [sp500, cac40]).select(&:result)
    end

    def last_date = indexes.map(&:last_date).max
    def stocks = RecordDays::Stock::ALL

    private

    def cac40 = index("CAC 40", "^FCHI")
    def sp500 = index("S&P 500", "^GSPC", from: SP500_FROM)

    def index(name, symbol, from: nil)
      Index.new(name: name, symbol: symbol, result: Assets::ExtremesService.call(symbol: symbol, from: from))
    end
  end
end
