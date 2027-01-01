# frozen_string_literal: true

module Drawdowns
  class ShowPage
    THRESHOLD = 30

    attr_reader :stock

    delegate :symbol, :name, :market, :market_name, :listed?, to: :stock

    def self.stocks = RecordDays::Stock::ALL
    def self.find(symbol) = stocks.find { |stock| stock.symbol == symbol }

    def self.build(symbol:)
      new(stock: find(symbol) || raise(ActiveRecord::RecordNotFound))
    end

    def initialize(stock:)
      @stock = stock
      raise ActiveRecord::RecordNotFound if result.nil? || episodes.empty?
    end

    def last_date = result.as_of
    def first_date = stock.records_from || result.first_date
    def falls = episodes.reverse

    def share_picture
      asset = Asset.find_by(symbol: symbol)
      SharePictures::DrawdownPicture.new(stock: stock, asset: asset) if asset&.current_price_date
    end

    def chart
      Charts::BelowHigh.new(result.lowest_months.select { |date, _| date >= drawn_from }, threshold: -THRESHOLD)
    end

    # The fall from our first price, which may have begun before, unless that was the first day on the market.
    def uncounted
      result.episodes.find { |fall| fall.peak_date == result.first_date } if first_date == result.first_date && !listed?
    end

    def prices_from = result.first_date

    def start_note
      return "listed" if listed?

      stock.records_from == stock.from ? "start" : "airbus"
    end

    def under_way = episodes.reject(&:recovered?).last
    def recoveries = episodes.select(&:recovered?).map { |fall| days_to_record(fall) }
    def days_to_record(fall) = (fall.recovery_date - fall.peak_date).to_i
    def others = self.class.stocks - [stock]

    # From the record close of the stock to its lowest close. Nil if the market has no close on one of the two days.
    def market_change(fall)
      before, after = market_closes.values_at(fall.peak_date, fall.trough_date)
      ((after / before) - 1) * 100 if before && after
    end

    private

    # Over every price we have, since a high before the first day of the page can be the record.
    def result
      @result ||= Articles::DrawdownsService.call(symbol: symbol, since: nil, threshold: THRESHOLD,
                                                  from_first_close: true)
    end

    def episodes
      @episodes ||= result.episodes.select { |fall| fall.peak_date >= first_date } - [uncounted]
    end

    # Below a record that the table counts from.
    def drawn_from = [first_date, *(result.episodes - episodes).filter_map(&:recovery_date)].max

    def market_closes
      @market_closes ||= begin
        days = falls.flat_map { |fall| [fall.peak_date, fall.trough_date] }
        Assets::Value.joins(:asset).where(assets: { symbol: market }, date: days).pluck(:date, :close).to_h
      end
    end
  end
end
