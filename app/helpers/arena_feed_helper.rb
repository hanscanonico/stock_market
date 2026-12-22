# frozen_string_literal: true

module ArenaFeedHelper
  # Permanent, unlike an address: a reader shows an entry again if its id changes.
  def arena_feed_id(name)
    "tag:#{URI(SeoHelper::SITE_URL).host},2026:alpha-arena/#{I18n.locale}/#{name}"
  end

  # For the page's head, where feed readers look for it.
  def arena_feed_discovery
    content_for(:head) { auto_discovery_link_tag(:atom, arena_feed_url, title: t("arena.feed.title")) }
  end

  # Whole addresses, as a feed is read away from the site.
  def arena_feed_decisions(day)
    safe_join(day.decisions.map do |page, decision|
      name = link_to(page.title, alpha_arena_agent_url(page.agent.slug))
      safe_join([tag.h3(name), tag.p(arena_feed_trades(page.trades_after(decision))),
                 tag.p(decision.rationale, lang: "en")])
    end)
  end

  private

  def arena_feed_trades(trades_by_side)
    return t("arena.agent.decisions.no_trade") if trades_by_side.empty?

    sides = Arena::Trade::SIDES.select { |side| trades_by_side.key?(side) }
    safe_join(sides.map do |side|
      t("arena.agent.decisions.#{side}_html", assets: arena_feed_assets(trades_by_side[side].map(&:asset).uniq))
    end, " · ")
  end

  def arena_feed_assets(assets)
    safe_join(assets.map { |asset| link_to(asset.symbol, instrument_url(symbol: asset.symbol)) }, ", ")
  end
end
