# frozen_string_literal: true

module Markets
  class DayPage < PeriodPage
    INDEXES = { sp500: TradingDays::INDEX, cac40: "^FCHI" }.freeze
    RANKED_STOCKS = 5
    SMALLEST_MOVE = 0.1

    Close = Data.define(:index, :level, :change)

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
    def groups = @groups ||= closes.reject { |group| group.key == :currencies || bond_holiday?(group) }
    def precision = 2

    # Paris can be closed on a day New York trades.
    def indexes = @indexes ||= INDEXES.filter_map { |index, symbol| close_of(index, symbol) }

    def previous = @previous ||= trading_days.before(day)
    def following = @following ||= trading_days.after(day)

    def month = (day.beginning_of_month if PeriodService.months.include?(day.beginning_of_month))
    def running_year = (year if month.nil? && PeriodService.years.include?(year))

    # nil before 2025: companies bought or delisted since are missing from our list.
    def stock_moves
      return if day < Assets::PeriodPerformersService::FIRST_MONTH

      Assets::OneDayMovesService.call(dates: day..day, limit: RANKED_STOCKS, min_percent: SMALLEST_MOVE)
    end

    private

    def period = day..day

    # Bonds have holidays of their own, on which the source repeats the yields of the day before.
    def bond_holiday?(group) = group.key == :yields && group.rows.all? { |row| row.change.zero? }

    def close_of(index, symbol)
      bars = Assets::Value.where(asset_id: Asset.where(symbol: symbol).select(:id))
                          .where(date: (day - PeriodService::HOLIDAY_DAYS)..day)
                          .reorder(date: :desc).limit(2).pluck(:date, :close)
      return unless bars.size == 2 && bars.first.first == day

      last, before = bars.map(&:last)
      Close.new(index: index, level: last,
                change: PriceChange.new(first_price: before, last_price: last).percent_change)
    end
  end
end
