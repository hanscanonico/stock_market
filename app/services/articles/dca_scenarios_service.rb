# frozen_string_literal: true

module Articles
  # Monthly investing from several start dates to the latest close, through the same calculator as the simulator.
  class DcaScenariosService
    include Callable
    include ArticleDataQueries

    # The axis names a year in five.
    FEWEST_YEARS_DRAWN = 5

    # +years+ are { year => [value, money paid in] } at the last close of each, and today for the current one.
    Row = Data.define(:start_date, :investments, :invested, :value, :gain_percent, :years) do
      def chart = (Charts::Columns.new(years) if years.size >= FEWEST_YEARS_DRAWN)
    end
    Result = Data.define(:as_of, :series, :amount, :rows)

    def initialize(symbol:, amount:, start_dates:)
      @symbol = symbol
      @amount = amount
      @start_dates = Array(start_dates).map { |date| date.is_a?(String) ? Date.parse(date) : date }
    end

    def call
      asset = find_assets([@symbol]).first
      return unless asset

      cached("dca_scenarios", [asset], @symbol, @amount, @start_dates, Date.current) { compute(asset) }
    end

    private

    def compute(asset)
      bars = asset.asset_values.on_or_before(Date.current).chronological.bars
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
      result = simulate(asset, bars, start, through: Date.current)
      today = { Date.current.year => result.values_at(:final_value, :total_invested) }
      Row.new(start_date: start, investments: result[:investment_count], invested: result[:total_invested],
              value: result[:final_value], gain_percent: result[:gain_loss_percent],
              years: years(asset, bars, start).merge(today))
    end

    def simulate(asset, bars, start, through:)
      Investments::SimulationCalculatorService.call(asset: asset, amount: @amount, start_date: start, end_date: through,
                                                    bars: bars)
    end

    # Through the year of the last close: a purchase of January 1 is not part of the year before.
    def years(asset, bars, start)
      chart = simulate(asset, bars, start, through: [bars.last.date.end_of_year, Date.current].min)[:chart_data]
      lines = chart[:datasets].to_h { it.values_at(:key, :data) }
      paid, value = lines.values_at(:cumulative_invested, :portfolio_value)
      chart[:labels].zip(value, paid).to_h { |day, *amounts| [day[0, 4].to_i, amounts] }
    end
  end
end
