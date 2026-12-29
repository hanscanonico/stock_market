# frozen_string_literal: true

module Assets
  # The week's tests of the ready-made strategies on one US stock, ranked with simply holding it. Read like
  # StrategyTests, which covers the few assets whose tests have their own pages.
  class StockStrategyTests
    include ShortRanking

    Row = Data.define(:name, :slug, :rule, :value, :drop) do
      def path_params = slug && { slug: slug }
    end

    # Nil until every strategy has a recent result on it.
    def self.for(asset)
      keys = Arena::StockResult.strategies
      results = Arena::StockResult.recent.where(example_symbol: asset.symbol, example_key: keys).to_a
      new(asset, results) if results.size == keys.size
    end

    def initialize(asset, results)
      @asset = asset
      @results = results
    end

    def title = I18n.t("assets.show.strategy_tests.title", asset: @asset.processed_name)
    def asset_in_text = @asset.symbol
    def starts_on = @results.first.starts_on
    def ends_on = @results.first.data_through

    def total = @results.size
    def won = @results.count(&:beat_holding?)
    def tally = I18n.t("assets.show.strategy_tests.tally", count: won, total: total)

    def left_out_note = nil
    def own_page? = false

    def rows
      @rows ||= [holding, *strategies].sort_by.with_index { |row, index| [-row.value, index] }
    end

    private

    def holding
      result = @results.first
      Row.new(name: I18n.t("arena.examples.single.holding"), slug: nil, rule: nil, value: result.holding_value,
              drop: result.holding_max_drawdown_pct)
    end

    def strategies
      @results.sort_by(&:example_key).map do |result|
        template = Arena::RuleTemplate.find(result.example_key)
        Row.new(name: template.name, slug: template.slug, rule: template.rule_on(asset_in_text),
                value: result.final_value, drop: result.max_drawdown_pct)
      end
    end
  end
end
