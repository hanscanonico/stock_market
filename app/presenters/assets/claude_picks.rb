# frozen_string_literal: true

module Assets
  # What the Arena's Claude agents last wrote about an asset, and what they did with it.
  class ClaudePicks
    RECENT_DAYS = 14

    Quote = Data.define(:agent, :on, :rank, :total, :reason)

    # Nil unless a Claude agent has picked it lately: an old reason would read as today's view.
    def self.for(asset)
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
      @held_on ||= Arena::Decision.status_succeeded.where(agent: agents).maximum(:as_of)
    end

    def held
      @held ||= Arena::Position.status_open.where(asset: @asset).joins(:round)
                               .merge(Arena::Round.status_open.where(agent: agents)).count
    end

    def agents_count = agents.size

    def purchases
      @purchases ||= Arena::PurchaseRecord.new(
        Arena::PurchaseOutcomesService.call(round_ids: Arena::Round.where(agent: agents).ids, asset_id: @asset.id)
      )
    end

    private

    def agents
      @agents ||= Arena::Agent.active.listed.where(user_id: nil, strategy_key: Arena::StrategyRegistry.claude_keys).to_a
    end

    def recent_quotes
      Arena::Decision.status_succeeded.where(agent: agents, as_of: RECENT_DAYS.days.ago.to_date..)
                     .where("picks @> ?", [{ asset_id: @asset.id }].to_json)
                     .select(:id, :arena_agent_id, :as_of, :picks).map { |decision| quote(decision) }
    end

    def quote(decision)
      index = decision.pick_asset_ids.index(@asset.id)
      Quote.new(agent: agents.find { |agent| agent.id == decision.arena_agent_id }, on: decision.as_of,
                rank: index + 1, total: decision.picks.size, reason: decision.picks[index]["reason"])
    end
  end
end
