# frozen_string_literal: true

module Assets
  # What the Arena's Claude agents last wrote about an asset, and what they did with it.
  class ClaudePicks
    RECENT_DAYS = 14

    # +dropped+: the model has decided again since, and left the asset out.
    Quote = Data.define(:agent, :on, :rank, :total, :reason, :dropped)

    # Nil unless a Claude agent picked it lately. The frozen price of a company already paid out only looks calm.
    def self.for(asset)
      return if Asset.fate_for(asset.symbol) || AssetTakeover.closed(asset.symbol, on: Date.current)

      picks = new(asset)
      picks if picks.quotes.any?
    end

    def initialize(asset)
      @asset = asset
    end

    # The newest of each model, and its best ranked when several of its agents picked the asset that day.
    def quotes
      @quotes ||= recent_quotes.group_by { |quote| quote.agent.strategy_key }.values
                               .map { |quotes| quotes.min_by { |quote| [-quote.on.jd, quote.rank] } }
                               .sort_by { |quote| [-quote.on.jd, quote.rank, quote.agent.name] }
    end

    def title = I18n.t("assets.show.claude_picks.title", name: @asset.processed_name)

    def held_on
      @held_on ||= Arena::Snapshot.joins(:round).merge(open_rounds).maximum(:date)
    end

    def held
      @held ||= Arena::Position.status_open.where(asset: @asset).joins(:round).merge(open_rounds).count
    end

    def agents_count = agents.size

    # A retired agent's purchases still count, as they do on the Claude page.
    def purchases
      @purchases ||= Arena::PurchaseRecord.new(
        Arena::PurchaseOutcomesService.call(round_ids: Arena::Round.where(agent: house_agents).ids, asset_id: @asset.id)
      )
    end

    # The price is measured in it, and the S&P 500 in dollars.
    def foreign_currency
      @asset.currency_or_usd unless @asset.currency_or_usd == "USD"
    end

    private

    def house_agents
      Arena::Agent.listed.where(user_id: nil, strategy_key: Arena::StrategyRegistry.claude_keys)
    end

    def agents
      @agents ||= house_agents.active.to_a
    end

    def open_rounds = Arena::Round.status_open.where(agent: agents)

    def recent_quotes
      decisions.where(as_of: RECENT_DAYS.days.ago.to_date..).where("picks @> ?", [{ asset_id: @asset.id }].to_json)
               .select(:id, :arena_agent_id, :as_of, :picks).map { |decision| quote(decision) }
    end

    def quote(decision)
      agent = agents.find { |candidate| candidate.id == decision.arena_agent_id }
      index = decision.pick_asset_ids.index(@asset.id)
      Quote.new(agent: agent, on: decision.as_of, rank: index + 1, total: decision.picks.size,
                reason: decision.picks[index]["reason"], dropped: last_decided[agent.strategy_key] > decision.as_of)
    end

    # { strategy key => the day its agents last decided }
    def last_decided
      @last_decided ||= decisions.joins(:agent).group("arena_agents.strategy_key").maximum(:as_of)
    end

    def decisions = Arena::Decision.status_succeeded.where(agent: agents)
  end
end
