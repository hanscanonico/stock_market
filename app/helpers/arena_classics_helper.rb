# frozen_string_literal: true

module ArenaClassicsHelper
  def arena_classics_path(section) = public_send(:"arena_#{section}_path")
  def arena_classics_url(section) = public_send(:"arena_#{section}_url")
  def arena_classic_path(classic) = public_send(:"arena_#{classic.section.singularize}_path", classic.slug)
  def arena_classic_url(classic) = public_send(:"arena_#{classic.section.singularize}_url", classic.slug)

  # In the words of the page's own kind, such as "arena.portfolios.headline".
  def arena_classics_text(page, key, **) = t("arena.#{page.section}.#{key}", **)

  def arena_classics_answer(page)
    total = page.tested.size
    calmer = page.calmer.size
    since = l(page.starts_on, format: "%B %Y")
    [arena_classics_text(page, :winners, count: page.winners.size, total: total, since: since),
     arena_classics_text(page, calmer == total ? :all_calmer : :calmer, count: calmer)].join(" ")
  end

  # The one that made the most, then the one that fell the least.
  def arena_classics_extremes(page)
    best = t("arena.classics.best", name: page.best.classic.in_text, stake: arena_money(Arena::Backtest::STAKE),
                                    value: arena_money(page.best.value), market: arena_money(page.market.value))
    calmest = t("arena.classics.calmest", name: page.calmest.classic.in_text, drop: arena_pct(page.calmest.drop),
                                          market: arena_pct(page.market.drop))
    [best, calmest].map(&:upcase_first).join(" ")
  end

  def arena_classics_luck(page)
    row = page.luckiest or return
    low, high = row.later.map { |value| arena_money(value) }
    arena_classics_text(page, :luck, name: row.classic.in_text, low: low, high: high)
  end

  def arena_later_range(row)
    return "—" unless row.later

    low, high = row.later.map { |value| arena_money(value) }
    t("arena.classics.range", low: low, high: high)
  end

  # From one stored result to all those of its kind.
  def arena_all_tests_link(backtest)
    return link_to t("arena.examples.all"), arena_examples_path unless backtest.classic

    section = backtest.classic.section
    link_to t("arena.#{section}.see_all"), arena_classics_path(section)
  end

  # What it holds, in a few words.
  def arena_makeup(recipe)
    return arena_rotation_makeup(recipe) if recipe.is_a?(Arena::Rotation)

    recipe.parts.map { |part| arena_portfolio_part(part) }.to_sentence
  end

  # Such as "The best 3 of 9 over 6 months, or cash".
  def arena_rotation_makeup(rotation)
    choice = t("arena.rotations.makeup.#{rotation.listed.one? ? 'single' : 'best'}",
               count: rotation.places, total: rotation.listed.size, symbol: rotation.listed.first,
               months: t("arena.rotations.makeup.months", count: rotation.months))
    return choice unless rotation.refuge

    t("arena.rotations.makeup.or", choice: choice, refuge: rotation.refuge_symbol || t("arena.rotation.in_cash"))
  end

  def arena_fund_link(symbol, fund) = link_to(fund ? arena_asset_name(fund) : symbol, instrument_path(symbol))

  # Such as "60% US stocks".
  def arena_portfolio_part(part)
    t("arena.portfolios.part", percent: arena_quantity(part.percent, precision: 2),
                               kind: t("arena.portfolios.funds.#{part.symbol.downcase}"))
  end
end
