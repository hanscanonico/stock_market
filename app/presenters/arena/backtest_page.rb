# frozen_string_literal: true

module Arena
  class BacktestPage
    ROUNDS_PER_PAGE = 25
    FIRST_PAGE = ->(scope) { [nil, scope.limit(ROUNDS_PER_PAGE).to_a] }
    Year = Data.define(:year, :return_pct, :benchmark_return_pct) do
      def edge_pct = benchmark_return_pct && (return_pct - benchmark_return_pct)
    end
    Untouched = Data.define(:points) { include MeasuredCurve }

    def self.for_example(backtest)
      new(backtest: backtest, viewer: nil, ability: nil, paginate: FIRST_PAGE)
    end

    def self.build(token:, ability:, viewer: nil, paginate: FIRST_PAGE)
      new(backtest: Backtest.find_by!(token: token), viewer: viewer, ability: ability, paginate: paginate)
    end

    def initialize(backtest:, viewer:, ability:, paginate:)
      @backtest = backtest
      @viewer = viewer
      @ability = ability
      @paginate = paginate
    end

    attr_reader :backtest

    delegate :status_succeeded?, :finished?, :starts_on, :ends_on, :data_through, :final_value, :total_return_pct,
             :rounds_count, :best_round_pct, :worst_round_pct, :fees_paid, :strategy_label, :frictionless?,
             :benchmark_symbol, :benchmark_return_pct, :settings, :recipe, :rulebook, :continuous?,
             :trade_record, :random_dates, :same_fall_verdict, :same_fall, to: :@backtest

    # { buy: params, sell: params } for the alert form, on a test of one asset.
    def alerts
      return {} unless status_succeeded? && rulebook&.symbols&.one?

      asset_id = Asset.still_quoted.where(symbol: rulebook.symbols).pick(:id)
      asset_id ? rulebook.alerts.transform_values { |condition| condition.merge("asset_id" => asset_id) } : {}
    end

    # For its owner only: the other test may never have been shared.
    def comparison
      return @comparison if defined?(@comparison)

      @comparison = (BacktestComparison.build(@backtest) if owner?)
    end

    # Also for whoever was sent the link, who wants to know how many tries the result was picked from.
    def versions
      return @versions if defined?(@versions)

      @versions = @backtest.versions
    end

    def kept_years
      return @kept_years if defined?(@kept_years)

      @kept_years = KeptYears.of(@backtest)
    end

    def can_show_kept_years? = owner? && status_succeeded? && kept_years.waiting?

    # Also for whoever was sent the link: the ready-made tests are public.
    def peers
      return @peers if defined?(@peers)

      @peers = BacktestPeers.build(@backtest)
    end

    def owner?
      @viewer.present? && @viewer.id == @backtest.user_id
    end

    # Only its owner sees the name they gave it: anyone may have been sent the link.
    def name = (@backtest.name if owner?)
    def savable? = owner? && status_succeeded?

    # "Golden cross on Apple": rules are told apart by what they trade.
    def title
      rulebook ? I18n.t("arena.examples.single.name", name: strategy_label, asset: traded_in_text) : strategy_label
    end

    def heading = name || title

    def failed?
      @backtest.status_failed? || @backtest.stalled?
    end

    def running?
      !finished? && !@backtest.stalled?
    end

    # Averages and win rates over a handful of rounds mislead, as on the leaderboard (STO-91).
    def averages?
      rounds_count.to_i >= LeaderboardPage::MIN_SETTLED_ROUNDS
    end

    def settled_rounds_count = @settled_rounds_count ||= @backtest.rounds.status_settled.count

    # The figures leave out a first round that the start date cut. Results stored by earlier versions count it.
    def round_left_out? = settled_rounds_count > rounds_count.to_i
    def left_out?(round) = round.position == 1 && round_left_out?

    def min_rounds_for_averages
      LeaderboardPage::MIN_SETTLED_ROUNDS
    end

    def win_rate_pct
      return if rounds_count.to_i.zero?

      @backtest.winning_rounds_count * 100.0 / rounds_count
    end

    def average_round_pct
      @backtest.average_round_pct if averages?
    end

    def skipped_trades
      @backtest.skips.values.sum
    end

    def chart_data
      LineChart.payload(points.map(&:first), [LineChart.line(strategy_label, points.map(&:last)), *reference_lines])
    end

    def annual_return_pct = EquityCurve.annual_return_pct(points)
    def benchmark_annual_return_pct = EquityCurve.annual_return_pct(benchmark_points)
    def max_drawdown = EquityCurve.max_drawdown_pct(points)
    def benchmark_max_drawdown = EquityCurve.max_drawdown_pct(benchmark_points)

    # Splitting a list of one is the benchmark again.
    def even_split? = @backtest.even_split.any? && @backtest.even_split_size != 1
    def even_split_final_value = even_split_points.last&.last
    def even_split_return_pct = Backtest.return_pct(even_split_final_value)
    def even_split_annual_return_pct = EquityCurve.annual_return_pct(even_split_points)
    def even_split_label = I18n.t("arena.backtests.summary.even_split", count: @backtest.even_split_size)

    # Nil for a split priced once a week, which would miss part of the fall: docs/adr/0020-arena-rules.md.
    def even_split_max_drawdown
      EquityCurve.max_drawdown_pct(even_split_points) if even_split? && even_split_points.size == points.size
    end

    def even_split_verdict
      return unless even_split? && lead

      if final_value > even_split_final_value then lead.positive? ? :beaten : :list_fell_short
      elsif lead.positive? then :list_did_it
      else :missed
      end
    end

    # The same mix, never rebalanced: only beside one that was.
    def untouched
      return @untouched if defined?(@untouched)

      @untouched = (Untouched.new(points: @backtest.untouched) if @backtest.untouched.any?)
    end

    def late_starts
      starts = @backtest.late_starts
      LateStarts.new(starts: starts, first_day: points.first.first, benchmark: benchmark_points) if starts.any?
    end

    # [[symbol, the day the strategy could choose it from]], the day nil for one that it never could.
    def late_assets = @backtest.late_assets.map { |symbol, day| [symbol, day&.to_date] }

    def verdict
      return :level if @backtest.level_with_holding?

      lead&.positive? ? :ahead : :behind
    end

    # What the strategy made beyond the benchmark, in dollars; nil without one.
    def lead
      final_value - benchmark_final_value if final_value && benchmark?
    end

    def years
      benchmark = EquityCurve.yearly_returns(benchmark_points)
      EquityCurve.yearly_returns(points).map do |year, return_pct|
        Year.new(year: year, return_pct: return_pct, benchmark_return_pct: benchmark[year])
      end.reverse
    end

    def trades_count
      @trades_count ||= @backtest.rounds.sum(:trades_count)
    end

    def benchmark?
      @backtest.benchmark.any?
    end

    def benchmark_name = Asset.named(benchmark_symbol).common_name

    def benchmark_label
      I18n.t("arena.backtests.summary.benchmark", asset: benchmark_name)
    end

    def benchmark_note
      return if benchmark? || benchmark_symbol.blank?

      I18n.t("arena.backtests.summary.no_benchmark", asset: benchmark_name, date: I18n.l(starts_on, format: :long))
    end

    def benchmark_final_value
      @backtest.benchmark.last&.last
    end

    def chart_options
      LineChart.options(LineChart::MONEY, y_axis: { type: "logarithmic" }) # compounding spans decades
    end

    def settings_check
      return @settings_check if defined?(@settings_check)

      @settings_check = SettingsCheckPanel.build(backtest: @backtest, owner: owner?, ability: @ability)
    end

    def live_updates? = running? || settings_check&.running?

    def rounds
      paginated_rounds.last
    end

    def rounds_pagy
      paginated_rounds.first
    end

    # Only a run that went to the newest bar: re-running a window that ended in the past would change the window.
    def rerun_params
      return unless owner? && finished? && @backtest.through_latest && @ability.can?(:create, Backtest)

      newest = UniverseService.candidates(@backtest.agent).newest_price_date
      agent_settings.merge(starts_on: starts_on.iso8601) if newest && data_through && newest > data_through
    end

    def enter_arena?
      owner? && status_succeeded?
    end

    def can_create_agent?
      @ability.can?(:create, Agent)
    end

    def upgrade_to_enter_arena?
      enter_arena? && !can_create_agent? && Entitlement.arena_agent_limit(@viewer).present?
    end

    def enter_arena_params
      return unless enter_arena? && can_create_agent?

      listed = !continuous? && !frictionless? && @ability.can?(:publish, Agent)
      agent_settings.merge(public: listed ? "1" : "0", from: (@backtest.token if name)).compact
    end

    private

    def traded_in_text
      symbols = rulebook.symbols
      return Asset.named(symbols.first).name_in_text if symbols.one?

      I18n.t("arena.rulebook.in_text.#{symbols.any? ? 'chosen' : rulebook.category || 'any'}", count: symbols.size)
    end

    def reference_lines
      [(LineChart.held(benchmark_label, benchmark_points.map(&:last), asset: benchmark_name) if benchmark?),
       (LineChart.even_split(even_split_label, even_split_points.to_h.values_at(*points.map(&:first))) if even_split?),
       (LineChart.untouched(untouched.values) if untouched),
       (LineChart.same_fall(same_fall, asset: benchmark_name) if same_fall)].compact
    end

    def agent_settings
      { strategy_key: @backtest.strategy_key, horizon: @backtest.horizon,
        config: StrategyRegistry.tunable_settings(@backtest.config).transform_values { |value| numbered(value) },
        frictionless: (frictionless? ? "1" : nil) }.compact
    end

    # Rails sorts a list's fields by name in a button's form, which would mix one rule's fields with the next one's.
    def numbered(value)
      return value unless value.is_a?(Array) && value.first.is_a?(Hash)

      value.each_with_index.to_h { |row, index| [index.to_s, row] }
    end

    # Their days stay ISO 8601 text, as stored: the chart writes thousands of them back as they are.
    def points = @backtest.equity
    def benchmark_points = @backtest.benchmark
    def even_split_points = @backtest.even_split

    def paginated_rounds
      @paginated_rounds ||= @paginate.call(@backtest.rounds)
    end
  end
end
