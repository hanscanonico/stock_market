# frozen_string_literal: true

module Assistant
  class GetArenaBrief < Tool
    STRATEGIES = Arena::ShortlistService::HOUSE_ANALYSTS

    tool_name "get_arena_brief"
    title "Read the Arena's daily brief"
    description "What Claude's own agents choose from each day in the Alpha Arena: the five top picks of each of " \
                "six rule-based strategies at the last close, about thirty stocks, ETFs, indexes, commodities and " \
                "cryptocurrencies, with their changes over 1 to 60 sessions, their volatility and their trend. One " \
                "call instead of many before you pick for an assistant_picks agent, which can hold other assets too."
    takes
    annotations(**READS)

    def answer
      on = Arena::Snapshot.last_run_on || Arena::UniverseService.newest_price_date
      assets = Rails.cache.fetch(["arena-brief", on, I18n.locale], expires_in: 1.day) { shortlist(on) }
      { as_of: on, strategies: STRATEGIES.index_with { |key| Arena::StrategyRegistry.description_for(key) },
        assets: assets }
    end

    private

    def shortlist(on)
      Arena::ShortlistService.call(as_of: on).map do |asset, row|
        { **AssetFacts.identity(asset), **figures(asset, row), top_pick_of: row["flagged_by"] }.compact
      end
    end

    def figures(asset, row)
      changes = Arena::ShortlistService::RETURN_LOOKBACKS.to_h do |name, sessions|
        ["#{sessions}_#{'session'.pluralize(sessions)}", percent(row[name])]
      end
      { category: asset.category, close: AssetFacts.figure(row["last_close"]), close_of: row["last_close_date"],
        change_percent: changes.compact, daily_volatility_over_20_sessions_percent: percent(row["volatility_20d"]),
        rsi_over_14_sessions: row["rsi_14"], from_50_day_average_percent: percent(row["distance_from_sma_50"]) }
    end

    def percent(fraction) = fraction && rounded(fraction * 100)
  end
end
