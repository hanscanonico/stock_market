# frozen_string_literal: true

module Markets
  class DayPage < PeriodPage
    INDEXES = { sp500: TradingDays::INDEX, cac40: "^FCHI" }.freeze
    RANKED_STOCKS = 5
    SMALLEST_MOVE = 0.1

    # `since` names the close before, if it isn't the one of the other markets.
    Close = Data.define(:index, :level, :change, :since)

    attr_reader :day, :trading_days

    delegate :year, to: :day

    def self.build(day:, trading_days:) = new(day: day, trading_days: trading_days)

    def initialize(day:, trading_days:)
      super()
      @day = day
      @trading_days = trading_days
      raise ActiveRecord::RecordNotFound if groups.empty?
    end

    # No currencies: the source's daily close of a pair repeats the open of the day.
    def groups = @groups ||= closes.reject { |group| left_out.include?(group.key) }
    def precision = 2

    # Before 1962 there is nothing beside the S&P 500.
    def index_alone? = groups.sum { |group| group.rows.size } == 1

    # Paris can be closed on a day New York trades.
    def indexes = @indexes ||= INDEXES.filter_map { |index, symbol| close_of(index, symbol) }

    def previous = @previous ||= trading_days.before(day)
    def following = @following ||= trading_days.after(day)

    # A day has its page once its closes are in.
    def now = nil

    def month = (day.beginning_of_month if PeriodService.months.include?(day.beginning_of_month))

    # nil before 2025: companies bought or delisted since are missing from our list.
    def stock_moves
      return if day < Assets::PeriodPerformersService::FIRST_MONTH

      moves = Assets::OneDayMovesService.call(dates: day..day, limit: RANKED_STOCKS, min_percent: SMALLEST_MOVE)
      moves if moves.compared.positive?
    end

    private

    def period = day..day
    def left_out = BondHolidays.include?(day) ? %i[currencies yields] : %i[currencies]

    def close_of(index, symbol)
      bars = last_two_closes(symbol, (day - PeriodService::HOLIDAY_DAYS)..day)
      return unless bars.size == 2 && bars.first.first == day

      (_, last), (since, before) = bars
      Close.new(index: index, level: last, since: (since if previous && since != previous),
                change: PriceChange.new(first_price: before, last_price: last).percent_change)
    end

    def last_two_closes(symbol, dates)
      stored = Assets::Value.where(asset_id: Asset.where(symbol: symbol).select(:id), date: dates)
                            .pluck(:date, :close).to_h
      OfficialYearEnds.complete(symbol, stored, dates).sort.last(2).reverse
    end
  end
end
