# frozen_string_literal: true

module Arena
  # Read-side view model for an individual agent's detail page. Exposes the
  # agent's current open round, total portfolio value, and a per-position breakdown
  # with current prices and unrealized P&L.
  class AgentPage
    # Public agents are visible to everyone; private agents only to their owner.
    def self.build(slug:, viewer: nil)
      agent = Arena::Agent.active
                          .where("arena_agents.public = TRUE OR arena_agents.user_id = ?", viewer&.id)
                          .find_by!(slug: slug)
      new(agent: agent)
    end

    def initialize(agent:)
      @agent  = agent
      @round  = agent.current_round
      @latest = Assets::Value.maximum(:date)
    end

    attr_reader :agent, :round

    def current_value
      return nil unless @round && @latest

      @current_value ||= Arena::ValuationService.call(round: @round, on: @latest)
    end

    def positions
      return [] unless @round && @latest

      @positions ||= @round.positions.status_open.includes(:asset).map do |pos|
        close = Assets::Value.where(asset_id: pos.asset_id, date: ..@latest)
                             .order(date: :desc).first&.close
        pnl = close ? (close - pos.entry_price) * pos.shares : nil
        fee = Arena::FeeSchedule.entry_fee(shares: pos.shares, close: pos.entry_price,
                                           fees: @agent.fee_schedule_for(pos.asset.category))
        { position: pos, asset: pos.asset, shares: pos.shares,
          entry_fee: fee, current_price: close, unrealized_pnl: pnl }
      end
    end
  end
end
