# frozen_string_literal: true

module Assets
  # The ready-made strategies tested on one asset, ranked with simply holding it.
  class StrategyTests
    Row = Data.define(:name, :example, :value, :drop, :stance, :record, :annual_return_pct) do
      # The share of days in the asset; nil until a run on it has stored one.
      def invested_pct = example ? record&.days_invested_pct : 100

      def path_params = example&.path_params
    end

    # Nil without results to compare.
    def self.for(asset)
      return StockStrategyTests.for(asset) unless Arena::Example::ASSETS.include?(asset.symbol)

      of(Arena::Backtest.asset_examples.without_series.with_last_trade
                        .where(example_symbol: asset.symbol, example_key: Arena::RuleTemplate.all.map(&:key)))
    end

    # +runs+ are stored tests on the same asset.
    def self.of(runs)
      usable = runs.select(&:benchmark_value)
      comparable = same_days(usable)
      new(comparable, left_out: usable.size - comparable.size) if comparable.many?
    end

    # A run renewed on another day than the rest covers other days, so it can't be ranked with them.
    def self.same_days(runs)
      runs.group_by(&:ends_on).max_by { |ends_on, group| [group.size, ends_on] }&.last.to_a
    end
    private_class_method :same_days

    def initialize(runs, left_out:)
      @runs = runs.sort_by(&:example_key)
      @left_out = left_out
    end

    def title = I18n.t("assets.show.strategy_tests.title", asset: example.asset_in_text)

    def symbol = @runs.first.example_symbol
    def own_page? = true
    def data_through = @runs.filter_map(&:data_through).max
    def starts_on = @runs.first.starts_on
    def ends_on = @runs.first.ends_on

    def total = @runs.size
    def won = @runs.count(&:beat_holding?)
    def tally = I18n.t("assets.show.strategy_tests.tally", count: won, total: total)

    # Nil unless other strategies were last tested over other days.
    def left_out_note
      I18n.t("assets.show.strategy_tests.left_out", count: @left_out) if @left_out.positive?
    end

    def holding_tally
      held = rows.count { |row| row.stance&.held }
      I18n.t("assets.show.strategy_tests.holding_tally", count: held, total: total)
    end

    def rows
      @rows ||= [holding, *@runs.map { |run| row(run) }].sort_by.with_index { |row, index| [-row.value, index] }
    end

    # The strategies alone, from the highest final amount to the lowest.
    def ranked = rows.select(&:example)

    # From 1; nil for a strategy that isn't compared here.
    def rank_of(template) = ranked.index { |row| row.example.template == template }&.next

    def holding
      run = @runs.first
      @holding ||= Row.new(name: I18n.t("arena.examples.single.holding"), example: nil, value: run.benchmark_value,
                           drop: run.benchmark_max_drawdown_pct, stance: nil, record: nil,
                           annual_return_pct: annual_return_pct(run.benchmark_value))
    end

    private

    def example = @runs.first.example

    def row(run)
      Row.new(name: run.example.template.name, example: run.example, value: run.final_value, drop: run.max_drawdown_pct,
              stance: Arena::Stance.after(run.last_trade), record: run.trade_record,
              annual_return_pct: annual_return_pct(run.final_value))
    end

    def annual_return_pct(value)
      Arena::EquityCurve.annual_return_pct([[starts_on, Arena::Backtest::STAKE], [ends_on, value]])
    end
  end
end
