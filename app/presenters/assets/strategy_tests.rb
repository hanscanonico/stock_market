# frozen_string_literal: true

module Assets
  # The ready-made strategies tested on one asset, ranked with simply holding it.
  class StrategyTests
    Row = Data.define(:name, :example, :value, :drop)

    # Nil unless it is one of the few assets we test them on, with results to compare.
    def self.for(asset)
      return unless Arena::Example::ASSETS.include?(asset.symbol)

      runs = Arena::Backtest.asset_examples.without_series.where(example_symbol: asset.symbol).to_a
      latest = runs.map(&:ends_on).max
      # A run whose renewal failed covers other days, so it can't be ranked with the rest.
      comparable = runs.select { |run| run.ends_on == latest && run.benchmark_value }
      new(comparable) if comparable.many?
    end

    def initialize(runs)
      @runs = runs
    end

    def title = I18n.t("assets.show.strategy_tests.title", asset: example.asset_in_text)

    def lead
      I18n.t("assets.show.strategy_tests.lead", from: I18n.l(@runs.first.starts_on, format: :long),
                                                to: I18n.l(@runs.first.ends_on, format: :long))
    end

    def tally
      I18n.t("assets.show.strategy_tests.tally", count: @runs.count(&:beat_holding?), total: @runs.size)
    end

    def rows
      [holding, *@runs.map { |run| row(run) }].sort_by { |row| -row.value }
    end

    private

    def example = @runs.first.example

    def holding
      run = @runs.first
      Row.new(name: I18n.t("arena.examples.single.holding"), example: nil, value: run.benchmark_value,
              drop: run.benchmark_max_drawdown_pct)
    end

    def row(run)
      Row.new(name: run.example.template.name, example: run.example, value: run.final_value, drop: run.max_drawdown_pct)
    end
  end
end
