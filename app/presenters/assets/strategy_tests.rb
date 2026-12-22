# frozen_string_literal: true

module Assets
  # The ready-made strategies tested on one asset, ranked with simply holding it.
  class StrategyTests
    Row = Data.define(:name, :example, :value, :drop, :stance)

    # Nil unless it is one of the few assets we test them on, with results to compare.
    def self.for(asset)
      return unless Arena::Example::ASSETS.include?(asset.symbol)

      runs = Arena::Backtest.asset_examples.without_series.with_last_trade
                            .where(example_symbol: asset.symbol, example_key: Arena::RuleTemplate.all.map(&:key))
      comparable = same_days(runs.select(&:benchmark_value))
      new(comparable) if comparable.many?
    end

    # A run renewed on another day than the rest covers other days, so it can't be ranked with them.
    def self.same_days(runs)
      runs.group_by(&:ends_on).max_by { |ends_on, group| [group.size, ends_on] }&.last.to_a
    end
    private_class_method :same_days

    def initialize(runs)
      @runs = runs
    end

    def title = I18n.t("assets.show.strategy_tests.title", asset: example.asset_in_text)

    def starts_on = @runs.first.starts_on
    def ends_on = @runs.first.ends_on

    def tally
      I18n.t("assets.show.strategy_tests.tally", count: @runs.count(&:beat_holding?), total: @runs.size)
    end

    def holding_tally
      held = rows.count { |row| row.stance&.held }
      I18n.t("assets.show.strategy_tests.holding_tally", count: held, total: @runs.size)
    end

    def rows
      [holding, *@runs.map { |run| row(run) }].sort_by { |row| -row.value }
    end

    private

    def example = @runs.first.example

    def holding
      run = @runs.first
      Row.new(name: I18n.t("arena.examples.single.holding"), example: nil, value: run.benchmark_value,
              drop: run.benchmark_max_drawdown_pct, stance: nil)
    end

    def row(run)
      Row.new(name: run.example.template.name, example: run.example, value: run.final_value, drop: run.max_drawdown_pct,
              stance: Arena::Stance.after(run.last_trade))
    end
  end
end
