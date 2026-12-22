# frozen_string_literal: true

module Articles
  # Monthly investing from several start dates to the latest close, through the same calculator as the simulator.
  class DcaScenariosService
    include Callable
    include ArticleDataQueries

    Row = Data.define(:start_date, :investments, :invested, :value, :gain_percent)
    Result = Data.define(:as_of, :series, :amount, :rows)

    def initialize(symbol:, amount:, start_dates:)
      @symbol = symbol
      @amount = amount
      @start_dates = Array(start_dates).map { |date| date.is_a?(String) ? Date.parse(date) : date }
    end

    def call
      asset = find_assets([@symbol]).first
      return unless asset

      cached("dca_scenarios", [asset], @symbol, @amount, @start_dates) { compute(asset) }
    end

    private

    def compute(asset)
      as_of = latest_close(asset)&.first
      return if as_of.nil? || @start_dates.empty?

      rows = @start_dates.select { |start| covered?(asset, start, as_of) }.map { |start| row(asset, start, as_of) }
      Result.new(as_of: as_of, series: series_for(asset), amount: @amount, rows: rows) if rows.any?
    end

    # Buying across a hole in the history would fill at a stale close, so such a window is left out.
    def covered?(asset, start, as_of)
      return false unless start < as_of && close_near(asset, start)&.last&.positive?

      contiguous_segments(asset.asset_values.where(date: start..as_of).order(:date).pluck(:date, :close)).one?
    end

    def row(asset, start, as_of)
      result = Investments::SimulationCalculatorService.call(asset: asset, amount: @amount, start_date: start,
                                                             end_date: as_of)
      Row.new(start_date: start, investments: result[:investment_count], invested: result[:total_invested],
              value: result[:final_value], gain_percent: result[:gain_loss_percent])
    end
  end
end
