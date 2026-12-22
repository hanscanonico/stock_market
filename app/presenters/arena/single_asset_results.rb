# frozen_string_literal: true

module Arena
  # The stored results of the ready-made strategies on one asset at a time.
  class SingleAssetResults
    def self.build(templates: RuleTemplate.all)
      stored = Backtest.asset_examples.without_series.where(example_key: templates.map(&:key))
      new(templates: templates, stored: stored.index_by { |result| [result.example_key, result.example_symbol] })
    end

    def initialize(templates:, stored:)
      @templates = templates
      @stored = stored
    end

    delegate :any?, to: :@stored

    def symbols = Example::ASSETS.select { |symbol| @stored.keys.any? { |_, stored| stored == symbol } }
    def templates = @templates.select { |template| @stored.keys.any? { |stored, _| stored == template.key } }

    def result(template, symbol) = @stored[[template.key, symbol]]

    # Runs on one asset cover the same days, so any of them tells what holding it gave.
    def holding(symbol)
      @stored.values.find { |result| result.example_symbol == symbol }.benchmark_value
    end

    def tally
      results = @stored.values
      I18n.t("arena.examples.single.tally", total: results.size, won: results.count(&:beat_holding?),
                                            calmer: results.count(&:fell_less?))
    end
  end
end
