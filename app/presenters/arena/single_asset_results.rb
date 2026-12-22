# frozen_string_literal: true

module Arena
  # The stored results of the ready-made strategies on one asset at a time.
  class SingleAssetResults
    def self.build(templates: RuleTemplate.all)
      stored = Backtest.asset_examples.without_series.with_last_trade
                       .where(example_key: templates.map(&:key), example_symbol: Example::ASSETS)
      new(templates: templates, stored: stored.index_by { |result| [result.example_key, result.example_symbol] })
    end

    def initialize(templates:, stored:)
      @templates = templates
      @stored = stored
    end

    delegate :many?, to: :@stored

    def symbols = Example::ASSETS.select { |symbol| @stored.keys.any? { |_, stored| stored == symbol } }
    def templates = @templates.select { |template| @stored.keys.any? { |stored, _| stored == template.key } }

    def result(template, symbol) = @stored[[template.key, symbol]]
    def stance(result) = Stance.after(result.last_trade)

    # Nil while a failed refresh leaves the runs on different days, as no single figure is right for all.
    def holding(symbol)
      values = @stored.values.select { |result| result.example_symbol == symbol }.map(&:benchmark_value).uniq
      values.first if values.one?
    end

    def tally
      results = @stored.values
      I18n.t("arena.examples.single.tally", total: results.size, won: results.count(&:beat_holding?),
                                            calmer: results.count(&:fell_less?))
    end

    def holding_tally
      I18n.t("arena.examples.single.holding_tally", count: @stored.values.count { |result| stance(result).held })
    end
  end
end
