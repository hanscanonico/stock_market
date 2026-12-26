# frozen_string_literal: true

module Arena
  # Which of the ready-made strategies did best on one asset, and how that one did on the others.
  class AssetStrategiesPage
    Elsewhere = Data.define(:symbol, :first, :rank, :total)

    def self.build(asset:)
      singles = SingleAssetResults.build
      symbol = singles.compared.keys.find { |candidate| candidate.downcase == asset }
      raise ActiveRecord::RecordNotFound unless symbol

      new(symbol: symbol, singles: singles)
    end

    attr_reader :symbol, :tests

    def initialize(symbol:, singles:)
      @symbol = symbol
      @singles = singles
      @tests = singles.compared.fetch(symbol)
    end

    delegate :rows, :holding, :starts_on, :ends_on, to: :tests

    # What these strategies would do at the current price; nil with current prices switched off.
    def now
      @now ||= SignalsNow.build(@singles.positions.select { |position| position.example_symbol == symbol })
    end

    def asset_in_text = best.example.asset_in_text
    def total = tests.ranked.size

    def best = tests.ranked.first
    def beaten? = best.value <= holding.value

    # The strategy that fell the least from a high.
    def calmest = tests.ranked.max_by(&:drop)

    # Where the best strategy here finished on the other assets, best rank first.
    def elsewhere
      @elsewhere ||= @singles.compared.except(symbol).filter_map do |other, results|
        rank = results.rank_of(best.example.template)
        Elsewhere.new(symbol: other, first: results.ranked.first.name, rank: rank, total: results.ranked.size) if rank
      end.sort_by(&:rank)
    end

    def first_elsewhere = elsewhere.count { |other| other.rank == 1 }

    def chart_data
      dates = series(best).map(&:first)
      held = LineChart.held(holding.name, series(best, :benchmark).to_h.values_at(*dates), symbol: symbol)
      LineChart.payload(dates.map { |date| Date.iso8601(date) },
                        [LineChart.line(best.name, series(best).map(&:last)), calmest_line(dates), held].compact)
    end

    def chart_options = LineChart.options(LineChart::MONEY, y_axis: { type: "logarithmic" })

    # The best strategy here, ready to be changed.
    def form_params = { template: best.example.template.key, config: { symbols: [symbol] } }

    def studies = Studies.pages(@singles)

    private

    def calmest_line(dates)
      return if calmest == best

      LineChart.line(calmest.name, series(calmest).to_h.values_at(*dates), color: LineChart::EVEN_SPLIT_COLOR)
    end

    def series(row, name = :equity) = runs.fetch(row.example.key.values).public_send(name)

    def runs
      @runs ||= [best, calmest].uniq.to_h do |row|
        [row.example.key.values, Backtest.status_succeeded.select(:id, :equity, :benchmark).find_by!(row.example.key)]
      end
    end
  end
end
