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
        fees = buy_fees(open.map(&:asset_id))
        Arena::Valuation.new(market: Arena::StoredMarket.new, on: @latest).marks(open).map do |mark|
          position_row(mark, fees)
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
      @paginated_decisions ||= decision_log? ? @paginate.call(@agent.decisions.newest_first) : [nil, []]
    end
  end
end
