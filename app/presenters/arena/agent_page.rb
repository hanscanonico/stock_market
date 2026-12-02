# frozen_string_literal: true

module Arena
  class AgentPage
    DECISIONS_PER_PAGE = 10
    FIRST_PAGE = ->(scope) { [nil, scope.limit(DECISIONS_PER_PAGE).to_a] }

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

    def current_value
      return nil unless @round && @latest

      @current_value ||= Arena::ValuationService.call(round: @round, on: @latest)
    end

    def positions
      return [] unless @round && @latest

      @positions ||= begin
        open = @round.positions.status_open.includes(:asset).to_a
        prices = Arena::LatestPricesService.call(asset_ids: open.map(&:asset_id), on: @latest)
        rates = Arena::Valuation.new(market: Arena::StoredMarket.new, on: @latest).usd_rates(open)
        fees = buy_fees(open.map(&:asset_id))
        open.map do |pos|
          close = prices[pos.asset_id]
          { position: pos, asset: pos.asset, shares: pos.shares,
            entry_fee: fees[[pos.asset_id, pos.entry_date]], current_price: close,
            unrealized_pnl: unrealized_usd_pnl(pos, close, rates) }
        end
      end
    end

    # Every executed trade in the current round, newest first.
    def transactions
      return [] unless @round

      @transactions ||= @round.trades.includes(:asset).order(executed_on: :desc, id: :desc).to_a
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

    def buy_fees(asset_ids)
      @round.trades.side_buy.where(asset_id: asset_ids).to_h do |trade|
        [[trade.asset_id, trade.executed_on], trade.fee]
      end
    end

    def unrealized_usd_pnl(position, close, rates)
      return nil if position.entry_usd_price.nil?

      usd_close = Arena::Valuation.usd_close(position, close: close, rates: rates)
      usd_close && (position.shares * (usd_close - position.entry_usd_price))
    end

    def paginated_decisions
      @paginated_decisions ||= decision_log? ? @paginate.call(@agent.decisions.newest_first) : [nil, []]
    end
  end
end
