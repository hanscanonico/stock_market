# frozen_string_literal: true

module Arena
  # The stored results of the ready-made strategies on one asset at a time.
  class SingleAssetResults
    FILE_COLUMNS = { "closed_trades" => :closed_trades_count, "winning_trades" => :winning_trades_count,
                     "average_win_pct" => :average_win_pct, "average_loss_pct" => :average_loss_pct,
                     "days_invested_pct" => :days_invested_pct, "trading_costs" => :fees_paid,
                     "worst_drop_pct" => :max_drawdown_pct, "holding_worst_drop_pct" => :benchmark_max_drawdown_pct,
                     "holding_final_amount" => :benchmark_value,
                     "random_dates_beaten_pct" => :random_beaten_pct,
                     "random_dates_middle_amount" => :random_median_value }.freeze

    def self.file_rows = build.rows
    def self.file_columns = FILE_COLUMNS

    def self.build(templates: RuleTemplate.all, symbols: Example::ASSETS)
      stored = Backtest.asset_examples.without_series.with_last_trade
                       .where(example_key: templates.map(&:key), example_symbol: symbols)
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
    def rows = templates.flat_map { |template| symbols.filter_map { |symbol| result(template, symbol) } }

    # Nil for a result the others on its asset have overtaken: its last close isn't theirs.
    def stance(result)
      Stance.after(result.last_trade) if result.data_through == newest_days[result.example_symbol]
    end

    # Without the tests that a failed renewal left behind.
    def positions
      rows.filter_map do |result|
        stance = stance(result)
        SignalsPage::Position.new(result: result, stance: stance) if stance
      end
    end

    # Nil while a failed refresh leaves the runs on different days, as no single figure is right for all.
    def holding(symbol)
      values = @stored.values.select { |result| result.example_symbol == symbol }.map(&:benchmark_value).uniq
      values.first if values.one?
    end

    # { symbol => its strategies ranked with holding it }, for the assets with enough results.
    def compared
      @compared ||= @stored.values.group_by(&:example_symbol)
                           .transform_values { |results| Assets::StrategyTests.of(results) }.compact
    end

    # Holding's worst drop over the assets; nil without one.
    def deepest_fall_pct = @stored.values.filter_map(&:benchmark_max_drawdown_pct).min

    def win_rates = @win_rates ||= WinRates.new(@stored.values)

    def starts_on = @stored.values.map(&:starts_on).min
    def data_through = @stored.values.map(&:data_through).max

    def counts
      results = @stored.values
      { total: results.size, won: results.count(&:beat_holding?), calmer: results.count(&:fell_less?) }
    end

    def tally = I18n.t("arena.examples.single.tally", **counts)

    # Of the results that made less than holding and fell less; nil until each has its mix.
    def same_fall_tally
      results = @stored.values
      return if results.any?(&:same_fall_due?)

      verdicts = results.filter_map(&:same_fall_verdict)
      return if verdicts.empty?

      [same_fall_count(verdicts), I18n.t("arena.examples.single.same_fall.terms")].join(" ")
    end

    def holding_tally
      I18n.t("arena.examples.single.holding_tally", count: @stored.values.count { |result| stance(result)&.held })
    end

    private

    def same_fall_count(verdicts)
      scope = "arena.examples.single.same_fall"
      return I18n.t(verdicts.sole, scope: "#{scope}.alone") if verdicts.one?

      level = verdicts.count(:level)
      I18n.t("#{scope}.ahead", count: verdicts.count(:ahead), total: verdicts.size,
                               level: (I18n.t("#{scope}.level", count: level) if level.positive?))
    end

    def newest_days
      @newest_days ||= @stored.values.group_by(&:example_symbol)
                              .transform_values { |results| results.filter_map(&:data_through).max }
    end
  end
end
