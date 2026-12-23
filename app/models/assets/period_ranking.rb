# frozen_string_literal: true

module Assets
  # What a set of stocks returned from the last session before a period to its own last session, best first.
  class PeriodRanking
    # The last session of a period is at most this many days before the next one.
    HOLIDAY_DAYS = 7

    Performer = Data.define(:symbol, :name, :change_percent, :change_since)

    def initialize(stocks:, session_date:, dates:, min_price: 0)
      @stocks = stocks.to_a
      @session_date = session_date
      @dates = dates
      @min_price = min_price
    end

    def first_date = @first_date ||= last_session_before(@dates.begin)
    def last_date = @last_date ||= last_session_before(@dates.end + 1)

    def performers
      @performers ||= changes.map { |stock, change| performer(stock, change) }
                             .sort_by { |performer| [-performer.change_percent, performer.symbol] }
    end

    def risen = performers.count { |performer| performer.change_percent.positive? }

    def median
      sorted = changes.values.sort
      middle = sorted[((sorted.size - 1) / 2)..(sorted.size / 2)]
      (middle.sum / middle.size).round(1) if sorted.any?
    end

    # nil without a close on both days.
    def return_of(symbol)
      closes = Value.where(asset_id: Asset.where(symbol: symbol).select(:id), date: [first_date, last_date])
                    .order(:date).pluck(:close)
      change(*closes).round(1) if closes.size == 2
    end

    private

    def last_session_before(date) = values.where(date: (date - HOLIDAY_DAYS)...date).maximum(:date)

    def values = Value.where(asset_id: @stocks.map(&:id))

    def changes
      @changes ||= @stocks.select { |stock| ids_without_gap.include?(stock.id) }.filter_map do |stock|
        first = close_of(stock, first_date)
        last = close_of(stock, last_date)
        [stock, change(first, last)] if first&.positive? && last && last >= @min_price
      end.to_h
    end

    # A gap can hide a merger or a split that only the closes after it are adjusted for.
    def ids_without_gap
      @ids_without_gap ||= begin
        bars = values.where(date: first_date..last_date).group(:asset_id).count
        usual = bars.values.tally.max_by { |count, stocks| [stocks, count] }&.first
        bars.select { |_id, count| count >= usual }.keys.to_set
      end
    end

    def performer(stock, change)
      newest = close_of(stock, @session_date) if @session_date > last_date
      Performer.new(symbol: stock.symbol, name: stock.processed_name, change_percent: change.round(1),
                    change_since: (change(close_of(stock, last_date), newest).round(1) if newest))
    end

    def close_of(stock, date) = closes[[stock.id, date]]

    def closes
      @closes ||= values.where(date: [first_date, last_date, @session_date])
                        .pluck(:asset_id, :date, :close).to_h { |id, date, close| [[id, date], close] }
    end

    def change(first, last) = PriceChange.new(first_price: first, last_price: last).percent_change
  end
end
