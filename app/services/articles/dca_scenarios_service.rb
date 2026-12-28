# frozen_string_literal: true

module Articles
  # Monthly investing from several start dates to the latest close, or to that of +end_date+, as the simulator does it.
  class DcaScenariosService
    include Callable
    include ArticleDataQueries

    Row = Data.define(:start_date, :investments, :invested, :value, :gain_percent)
    Result = Data.define(:as_of, :series, :amount, :rows)

    def initialize(symbol:, amount:, start_dates:, end_date: nil)
      @symbol = symbol
      @amount = amount
      @start_dates = Array(start_dates).map { |date| date.is_a?(String) ? Date.parse(date) : date }
      @end_date = end_date
    end

    def call
      asset = find_assets([@symbol]).first
      return unless asset

      cached("dca_scenarios", [asset], @symbol, @amount, @start_dates, @end_date) { compute(asset) }
    end

    private

    def compute(asset)
      bars = asset.asset_values.on_or_before(@end_date || Date.current).chronological.bars
      return if bars.empty?

      rows = @start_dates.select { |start| covered?(bars, start) }.map { |start| row(asset, bars, start) }
      Result.new(as_of: bars.last.date, series: series_for(asset), amount: @amount, rows: rows) if rows.any?
    end

    # Buying across a hole in the history would fill at a stale close, so such a window is left out.
    def covered?(bars, start)
      return false unless start < bars.last.date && buyable?(bars.rfind { |bar| bar.date <= start }, start)

      contiguous_segments(bars.drop_while { |bar| bar.date < start }.map { |bar| [bar.date, bar.close] }).one?
    end

    def buyable?(bar, start)
      bar && start - bar.date <= START_TOLERANCE_DAYS && bar.close.positive?
    end

    def row(asset, bars, start)
      result = Investments::SimulationCalculatorService.call(asset: asset, amount: @amount, start_date: start,
                                                             end_date: bars.last.date, bars: bars)
      Row.new(start_date: start, investments: result[:investment_count], invested: result[:total_invested],
              value: result[:final_value], gain_percent: result[:gain_loss_percent])
    end
  end
end
