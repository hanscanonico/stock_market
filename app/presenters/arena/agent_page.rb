# frozen_string_literal: true

module Arena
  class AgentPage
    DECISIONS_PER_PAGE = 5
    DECISION_PAGE_SIZES = [5, 10, 25, 50].freeze
    TRADES_PER_PAGE = 25
    TRACK_RECORD_ROUNDS = 12
    FIRST_PAGE = ->(scope, limit:, **) { [nil, scope.limit(limit).to_a] }
    Curve = Data.define(:points) { include MeasuredCurve }
    DailyCosts = Data.define(:fees, :since, :share_pct)

    # Public agents are visible to everyone; private agents only to their owner. +paginate+ is the controller's
    # pagy, returning [pagy, records].
    def self.build(slug:, viewer: nil, paginate: FIRST_PAGE, at_current_prices: false)
      agent = Arena::Agent.active
                          .where("arena_agents.public = TRUE OR arena_agents.user_id = ?", viewer&.id)
                          .find_by!(slug: slug)
      new(agent: agent, paginate: paginate, at_current_prices: at_current_prices, viewer: viewer)
    end

    # Emails and the feed keep the closes of the last turn: they are read long after they were written.
    def initialize(agent:, paginate: FIRST_PAGE, at_current_prices: false, viewer: nil)
      @agent = agent
      @viewer = viewer
      @round = agent.current_round
      @last_turn = Standing.of([@round])[@round.id] if @round
      @live = LiveStandings.new(at_current_prices && @last_turn ? [@round] : [])
      @standing = @live.standings.fetch(@round&.id, @last_turn)
      @paginate = paginate
    end

    attr_reader :agent, :round, :live

    # The Random Monkey picks again every day, unlike the monkeys that results are set against.
    def daily_costs
      return unless @round && @agent.strategy_key == ClaudePage::BASELINE

      DailyCosts.new(fees: @round.fees_paid, since: @round.started_on,
                     share_pct: @round.fees_paid * 100 / @round.starting_cash)
    end

    # An agent's name is the same on every horizon, so a page title needs both.
    def title
      @agent.continuous? ? @agent.name : "#{@agent.name} (#{I18n.t("arena.horizons.#{@agent.horizon}")})"
    end

    def strategy_description
      Arena::StrategyRegistry.description_for(@agent.strategy_key)
    end

    # { length of round => the slug of the agent that plays the same strategy over it }. Empty for a member's own.
    def horizons
      return {} if @agent.user_id?

      @horizons ||= Agent.active.listed.where(user_id: nil, strategy_key: @agent.strategy_key)
                         .pluck(:horizon, :slug).to_h.slice(*Agent::HORIZONS)
    end

    delegate :recipe, :settings, to: :agent

    def valued_on = @last_turn&.on
    def current_value = @standing&.value
    def current_return = @standing&.return_pct

    def benchmark_return
      return @benchmark_return if defined?(@benchmark_return)

      @benchmark_return = @standing&.benchmark_return_pct
    end

    # For search engines, which keep what they read for weeks: [return, S&P 500's] at the last turn.
    def result_at_the_close
      return unless @last_turn

      benchmark = live.known? ? @last_turn.benchmark_return_pct : benchmark_return
      [@last_turn.return_pct, benchmark] if benchmark
    end

    def edge
      benchmark_return && (current_return - benchmark_return)
    end

    # What one stake became over every round, and the S&P 500 over the same days: nil without its prices.
    def record = Curve.new(points: equity)
    def market = (Curve.new(points: benchmark_points) if benchmark_points.any?)

    def chart?
      equity.size > 1
    end

    # The chart then rolls the result of one round into the next.
    def chained? = chart? && track_record.any?

    def outage
      return @outage if defined?(@outage)

      @outage = (Outage.since(equity.first.first) if equity.any?)
    end

    def chart_data
      lines = [LineChart.across(outage, days, LineChart.line(@agent.name, money(equity, days)))]
      lines << LineChart.market(money(benchmark_points, days)) if benchmark_points.any?
      LineChart.payload(days, lines)
    end

    def chart_options
      LineChart.options(LineChart::MONEY)
    end

    def track_record
      @track_record ||= settled_rounds.order(started_on: :desc, id: :desc).limit(TRACK_RECORD_ROUNDS).to_a
    end

    # { finished round => the Claude model that played it }, empty for the other agents.
    def models
      @models ||= decision_log? ? @agent.decisions.models_of(track_record) : {}
    end

    # { ends_on => how many rounds were ranked together }
    def cohort_sizes
      @cohort_sizes ||= Round.status_settled.where(horizon: @agent.horizon, ends_on: track_record.map(&:ends_on))
                             .group(:ends_on).count
    end

    def settled_count
      @settled_count ||= settled_rounds.on_record.count
    end

    def beaten_count
      @beaten_count ||= settled_rounds.on_record.beat_benchmark.count
    end

    def positions
      return [] unless @standing

      @positions ||= buy_fees.then { |fees| marks.map { |mark| position_row(mark, fees) } }
    end

    def positions_restated? = marks.any? { |mark| mark.position.shares_changed? }

    def transactions
      paginated_transactions.last
    end

    def transactions_pagy
      paginated_transactions.first
    end

    def can_backtest?
      Arena::StrategyRegistry.replayable?(@agent.strategy_key)
    end

    def own? = @viewer.present? && @agent.user_id == @viewer.id

    def decision_log?
      @agent.strategy.is_a?(Arena::Strategies::Claude)
    end

    def chosen_by_ai? = decision_log? || @agent.takes_picks?

    def awaits_picks? = own? && @agent.waits_for == :picks

    # The plan of a public agent's owner is nobody else's business.
    def pause_note
      I18n.t("arena.agent.pause_note.#{own? ? 'owner' : 'visitor'}",
             date: I18n.l(@agent.paused_at.to_date, format: :long), count: Entitlement::FREE_ARENA_AGENTS)
    end

    def not_started = I18n.t("arena.agent.not_started.#{@agent.waits_for}")

    # What an assistant wrote is for its user alone: docs/adr/0036-picks-from-an-ai-assistant.md.
    def decisions
      @decisions ||= paginated_decisions.last.each { |made| made.without_words if @agent.takes_picks? && !own? }
    end

    def decisions_pagy
      paginated_decisions.first
    end

    # What the agent then bought and sold, by side; empty after a turn without a trade.
    def trades_after(decision)
      @decided_trades ||= Trade.where(round: @agent.rounds, executed_on: decided_days).includes(:asset).order(:id)
                               .group_by { |trade| decisions.find { |made| made.as_of <= trade.executed_on } }
      @decided_trades.fetch(decision, []).group_by(&:side)
    end

    private

    def marks
      @marks ||= if @live.known?
                   @standing.marks
                 else
                   Arena::Valuation.new(market: Arena::StoredMarket.new, on: valued_on)
                                   .marks(HoldingsService.call(round: @round))
                 end
    end

    def equity
      @equity ||= EquityCurve.by_agent([@agent.id]).fetch(@agent.id, [])
    end

    def days = @days ||= LineChart.every_day(equity.map(&:first))
    def benchmark_points = @benchmark_points ||= Benchmark.live_series(days)

    def money(points, dates)
      values = points.to_h
      dates.map { |date| values[date]&.to_f&.round(2) }
    end

    def settled_rounds
      @agent.rounds.status_settled
    end

    # { asset id => what the purchases that make up its holding cost }
    def buy_fees
      held_since = marks.to_h { |mark| [mark.position.asset_id, mark.position.entry_date] }
      @round.trades.side_buy.where(asset_id: held_since.keys)
            .select { |trade| trade.executed_on >= held_since[trade.asset_id] }
            .group_by(&:asset_id).transform_values { |trades| trades.sum(&:fee) }
    end

    def position_row(mark, fees)
      position = mark.position
      { position: position, asset: position.asset, shares: position.shares,
        entry_fee: fees[position.asset_id], current_price: mark.quote.close,
        priced_at: (@live.fetched_at(position.asset_id) if @live.known?), value: mark.usd_value,
        price_as_of: (@live.quoted_at(position.asset_id) if @live.known?) || mark.quote.date,
        unrealized_pnl: mark.unrealized_pnl, price_note: price_note(mark) }
    end

    def price_note(mark)
      return nil unless mark.carried?
      return I18n.t("arena.agent.valued_at_entry_price") if mark.at_entry_price?

      I18n.t("arena.agent.priced_as_of", date: I18n.l(mark.quote.date, format: :long))
    end

    # Claude decides for one day. The lists of an assistant stand until the next one, which can be on a newer page.
    def decided_days
      return decisions.map(&:as_of) unless @agent.takes_picks?

      decisions.last.as_of...@agent.decisions.where(as_of: decisions.first.as_of.tomorrow..).minimum(:as_of)
    end

    def paginated_decisions
      return [nil, []] unless @agent.strategy.is_a?(Arena::Strategies::Decided)

      @paginated_decisions ||= @paginate.call(@agent.decisions.newest_first, limit: DECISIONS_PER_PAGE,
                                                                             available_limits: DECISION_PAGE_SIZES)
    end

    def paginated_transactions
      @paginated_transactions ||=
        if @round
          @paginate.call(@round.trades.includes(:asset).order(executed_on: :desc, id: :desc),
                         limit: TRADES_PER_PAGE, page_key: "trades_page", limit_key: "trades_items")
        else
          [nil, []]
        end
    end
  end
end
