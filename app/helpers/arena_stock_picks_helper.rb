# frozen_string_literal: true

module ArenaStockPicksHelper
  def arena_stock_picks_lead(page)
    sentences = [arena_counted("arena.stock_picks.lead", page.holdings.size, date: arena_date(page.held_on),
                                                                             agents: page.agents_count)]
    leaders = page.leaders
    if leaders.any?
      names = leaders.map { |holding| arena_asset_name(holding.asset) }.to_sentence
      sentences << t("arena.stock_picks.leaders", count: leaders.size, held: leaders.first.held_by, names: names)
    end
    sentences.join(" ")
  end

  # How all of Claude's purchases have done, as nothing says that today's will do better.
  def arena_stock_picks_record(page)
    record = page.purchases
    return t("arena.stock_picks.record.waiting") if record.measured.zero?

    random = page.random_purchases.beat_pct
    sentences = [arena_counted("arena.stock_picks.record.beat", record.measured, share: arena_share(record.beat_pct))]
    sentences << t("arena.stock_picks.record.random", share: arena_share(random)) if random
    sentences.join(" ")
  end

  # "NET (3) · SHOP": the number of agents, when there are several.
  def arena_traded_assets(counts)
    return t("arena.stock_picks.trades.none") if counts.blank?

    safe_join(counts.map do |asset, count|
      link = link_to(asset.symbol, instrument_path(symbol: asset.symbol), class: "font-mono")
      tag.span(count > 1 ? safe_join([link, " (#{count})"]) : link, class: "nowrap")
    end, " · ")
  end
end
