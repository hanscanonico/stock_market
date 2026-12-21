# frozen_string_literal: true

module Arena
  class AgentPage
    DECISIONS_PER_PAGE = 10
    TRADES_PER_PAGE = 25
    TRACK_RECORD_ROUNDS = 12
    FIRST_PAGE = ->(scope, limit:, **) { [nil, scope.limit(limit).to_a] }

    # Public agents are visible to everyone; private agents only to their owner. +paginate+ is the controller's
    # pagy, returning [pagy, records].
    def self.build(slug:, viewer: nil, ability: Ability.new(viewer), paginate: FIRST_PAGE)
      agent = Arena::Agent.active
                          .where("arena_agents.public = TRUE OR arena_agents.user_id = ?", viewer&.id)
                          .find_by!(slug: slug)
      new(agent: agent, ability: ability, paginate: paginate)
    end

    def initialize(agent:, ability: Ability.new(nil), paginate: FIRST_PAGE)
      @agent = agent
      @ability = ability
      @round  = agent.current_round
      @latest = Assets::Value.maximum(:date)
      @paginate = paginate
    end

    attr_reader :agent, :round

    def strategy_description
      I18n.t("arena.strategies.#{@agent.strategy_key}")
    end

    def setting_rows
      entry = Arena::StrategyRegistry.fetch(@agent.strategy_key)
      settings = entry.defaults.slice(*entry.params.keys).merge(@agent.config.symbolize_keys.slice(*entry.params.keys))
      settings.map { |key, value| [I18n.t("arena.agents.form.param_labels.#{key}"), value] }
    end

    def current_value
      return nil unless @round && @latest

      @current_value ||= Arena::ValuationService.call(round: @round, on: @latest)
    end

    def current_return
      @round&.return_pct_at(current_value)
    end

    def benchmark_return
      return nil if current_return.nil?

      @benchmark_return ||= Benchmark.new(from: @round.started_on, to: @latest)
                                     .return_pct(from: @round.started_on, to: @latest)&.to_f&.round(2)
    end

    def edge
      benchmark_return && (current_return - benchmark_return).round(2)
    end

    def max_drawdown
      EquityCurve.max_drawdown_pct(equity)
    end

    def chart?
      equity.size > 1
    end

    def chart_data
      dates = equity.map(&:first)
      benchmark = Benchmark.new(from: dates.first, to: dates.last).series(dates)
      lines = [LineChart.line(@agent.name, money(equity))]
      lines << LineChart.benchmark(I18n.t("arena.benchmark.name"), money(benchmark)) if benchmark.any?
      { labels: dates.map { |date| I18n.l(date, format: :session) }, datasets: lines }
    end

    def chart_options
      LineChart.options(LineChart::MONEY)
    end

    def track_record
      @track_record ||= settled_rounds.order(started_on: :desc, id: :desc).limit(TRACK_RECORD_ROUNDS).to_a
    end

    def settled_count
      @settled_count ||= settled_rounds.count
    end

    def beaten_count
      @beaten_count ||= settled_rounds.beat_benchmark.count
    end

    def positions
      return [] unless @round && @latest

      @positions ||= begin
        open = @round.positions.status_open.includes(:asset).to_a
        fees = buy_fees(open.map(&:asset_id))
        Arena::Valuation.new(market: Arena::StoredMarket.new, on: @latest).marks(open).map do |mark|
          position_row(mark, fees)
        end
      end
    end

    def transactions
      paginated_transactions.last
    end

    def transactions_pagy
      paginated_transactions.first
    end

    def can_backtest?
      Arena::StrategyRegistry.replayable?(@agent.strategy_key) && @ability.can?(:create, Arena::Backtest)
    end

    def decision_log?
      @agent.strategy.is_a?(Arena::Strategies::Claude)
    end

    def decisions
      paginated_decisions.last
    end

    def decisions_pagy
      paginated_decisions.first
    end

    private

    def equity
      @equity ||= EquityCurve.by_agent([@agent.id]).fetch(@agent.id, [])
    end

    def money(points)
      points.map { |_, value| value.to_f.round(2) }
    end

    def settled_rounds
      @agent.rounds.status_settled
    end

    def buy_fees(asset_ids)
      @round.trades.side_buy.where(asset_id: asset_ids).to_h do |trade|
        [[trade.asset_id, trade.executed_on], trade.fee]
      end
    end

    def position_row(mark, fees)
      position = mark.position
      { position: position, asset: position.asset, shares: position.shares,
        entry_fee: fees[[position.asset_id, position.entry_date]], current_price: mark.quote.close,
        unrealized_pnl: mark.unrealized_pnl, price_note: price_note(mark) }
    end

    def price_note(mark)
      return nil unless mark.carried?
      return I18n.t("arena.agent.valued_at_entry_price") if mark.at_entry_price?

      I18n.t("arena.agent.priced_as_of", date: I18n.l(mark.quote.date, format: :long))
    end

    def paginated_decisions
      @paginated_decisions ||=
        decision_log? ? @paginate.call(@agent.decisions.newest_first, limit: DECISIONS_PER_PAGE) : [nil, []]
    end

    def paginated_transactions
      @paginated_transactions ||=
        if @round
          @paginate.call(@round.trades.includes(:asset).order(executed_on: :desc, id: :desc),
                         limit: TRADES_PER_PAGE, page_key: "trades_page")
        else
          [nil, []]
        end
    end
  end
end
