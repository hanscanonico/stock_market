# frozen_string_literal: true

module Assets
  class QuartersService
    include Callable
    include ArticleDataQueries
    include FinishedMonths

    Quarter = Data.define(:year, :number, :change, :complete) do
      def last_day = Date.new(year, number * 3).end_of_month
    end
    Result = Data.define(:last_date, :quarters, :years)

    def initialize(symbol:)
      @symbol = symbol
    end

    def call
      asset = find_assets([@symbol]).first
      cached("quarters", [asset], @symbol) { compute(asset) } if asset
    end

    private

    def compute(asset)
      bars = closes_since_last_hole(asset)
      return if bars.empty?

      @month_ends = month_ends(bars)
      @closes = quarter_closes(bars)
      Result.new(last_date: bars.last.first, quarters: quarters, years: years) if quarters.any?
    end

    # By the last month of each quarter.
    def quarter_closes(bars)
      date, close = bars.last
      finished = @month_ends.select { |month, _| (month.month % 3).zero? }
      finished.merge(date.end_of_quarter.beginning_of_month => close)
    end

    def quarters
      @quarters ||= @closes.filter_map do |month, close|
        before = @closes[month << 3]
        next unless before

        Quarter.new(year: month.year, number: month.month / 3, change: change_percent(before, close),
                    complete: @month_ends.key?(month))
      end
    end

    def years
      @closes.keys.map(&:year).uniq.index_with do |year|
        month = [Date.new(year, 12), current_month].min
        before, close = @closes.values_at(month << month.month, month)
        change_percent(before, close) if before && close
      end
    end

    def current_month = @closes.keys.last
  end
end
