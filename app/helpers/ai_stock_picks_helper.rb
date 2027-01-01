# frozen_string_literal: true

module AiStockPicksHelper
  def ai_pick_change(growth, precision: 0) = article_growth(growth, precision: precision)
  def ai_pick_date(date) = l(date, format: :session)
  def ai_pick_horizon(key) = t("ai_stock_picks.horizons.#{key}")

  # The three parts of the answer, each from the figures shown.
  def ai_pick_answer(page)
    [ai_pick_year(page), ai_pick_now(page), ai_pick_recent(page)].compact
  end

  def ai_pick_year(page)
    year = page.summary_of(AiStockPicks::IndexPage::ANSWER)
    t("ai_stock_picks.answer.year_html", **ai_pick_figures(year)) if year
  end

  def ai_pick_now(page)
    now = page.summary_of(:now)
    name = page.most_named
    safe_join([t("ai_stock_picks.answer.now_html", **ai_pick_figures(now)),
               t("ai_stock_picks.answer.named", name: page.name_in_text(name.symbol), count: name.count,
                                                total: page.list_count)], " ")
  end

  def ai_pick_recent(page)
    return unless (trend = page.trend)

    recent = page.recent_summary
    year = page.summary_of(AiStockPicks::IndexPage::ANSWER)
    t("ai_stock_picks.answer.recent.#{trend}_html",
      lists: ai_pick_lists(recent.count), ahead: t("ai_stock_picks.answer.recent.ahead", count: recent.ahead),
      ahead_of_nasdaq: t("ai_stock_picks.answer.recent.ahead_of_nasdaq", count: recent.ahead_of_nasdaq),
      year_ahead: year.ahead, year_count: year.count)
  end

  # How little it proves: the lists share stocks and months, one publisher gives many, and the random bar is low.
  def ai_pick_proof(page)
    biggest = page.publishers.first
    parts = [t("ai_stock_picks.answer.proof.shared", count: page.counted.size),
             t("ai_stock_picks.answer.proof.publisher", publisher: biggest.key, count: biggest.count,
                                                        total: page.counted.size)]
    if page.ranked.any?
      parts << t("ai_stock_picks.answer.proof.random", beat: page.beat_most, count: page.ranked.size)
      parts << ai_pick_bar(page)
    end
    parts.join(" ")
  end

  def ai_pick_bar(page)
    return if page.ranked.empty?

    bar = page.random_behind * 2 > page.ranked.size ? "lower" : "not_lower"
    t("ai_stock_picks.answer.proof.bar.#{bar}", behind: page.random_behind, count: page.ranked.size)
  end

  def ai_pick_rank(outcome)
    return whole_percent(outcome.beaten_share) if outcome.beaten_share

    case outcome.uncounted
    when :young then t("ai_stock_picks.lists.young", date: ai_pick_date(outcome.counted_from))
    when :few_priced then t("ai_stock_picks.lists.few_priced")
    else "—"
    end
  end

  def ai_pick_group(group, count)
    key = group == :uncounted ? "uncounted" : "year"
    t("ai_stock_picks.lists.groups.#{key}", year: group, count: count)
  end

  def ai_pick_intro(page)
    t("ai_stock_picks.intro", models: page.models.to_sentence)
  end

  def ai_pick_figures(summary)
    standing = AiStockPicks::IndexPage.method(:standing)
    { vs_index: t("ai_stock_picks.answer.vs_index.#{standing.call(summary.stock, summary.index)}"),
      vs_nasdaq: t("ai_stock_picks.answer.vs_index.#{standing.call(summary.stock, summary.nasdaq)}"),
      lists: ai_pick_lists(summary.count), stock: ai_pick_change(summary.stock), index: ai_pick_change(summary.index),
      nasdaq: ai_pick_change(summary.nasdaq), ahead: summary.ahead, ahead_of_nasdaq: summary.ahead_of_nasdaq }
  end

  def ai_pick_lists(count) = t("ai_stock_picks.answer.lists", count: count)

  def ai_pick_list_name(list)
    t("ai_stock_picks.lists.name", publisher: list.publisher, about: list.about.fetch(I18n.locale.to_s))
  end

  def ai_pick_model(list)
    key = list.version ? "model_version" : "model"
    t("ai_stock_picks.lists.#{key}", model: list.chosen_by, version: list.version,
                                     date: ai_pick_date(list.published_on))
  end

  def ai_pick_stock(page, holding, list)
    parts = [(t("ai_stock_picks.lists.weight", weight: ai_pick_weight(holding, list)) if list.weighted?)]
    parts << ai_pick_fate(page, holding)
    parts << t("ai_stock_picks.lists.no_price") if holding.growth.nil?
    safe_join([parts.compact.join(", "), ai_pick_source(holding.symbol)].compact_blank, " ")
  end

  def ai_pick_fate(page, holding)
    takeover = page.takeover(holding.symbol)
    deal_on, deal_value = AiStockPicks::DEALS[holding.symbol]
    wiped_out = AiStockPicks::WIPED_OUT[holding.symbol]
    if takeover
      t("ai_stock_picks.lists.bought_out.#{holding.growth ? 'priced' : 'no_price'}",
        date: ai_pick_date(takeover.closed_on))
    elsif deal_on
      t("ai_stock_picks.lists.bought_out.in_shares", date: ai_pick_date(deal_on),
                                                     value: format_asset_price(deal_value, "USD"))
    elsif wiped_out then t("ai_stock_picks.lists.wiped_out", date: ai_pick_date(wiped_out))
    end
  end

  def ai_pick_counted(page)
    priced = t("ai_stock_picks.reading.priced.#{page.missing.empty? ? 'all' : 'some'}",
               priced: page.priced_count, count: page.symbol_count)
    t("ai_stock_picks.reading.counted", priced: priced)
  end

  def ai_pick_source(symbol)
    url = AiStockPicks.source(symbol)
    link_to(t("ai_stock_picks.lists.source"), url, rel: "nofollow noopener") if url
  end

  def ai_pick_weight(holding, list)
    whole_percent(list.share(holding.symbol) * 100)
  end

  def ai_pick_article(list)
    link = link_to(t("ai_stock_picks.lists.article"), list.url, rel: "nofollow noopener")
    parts = [t("ai_stock_picks.lists.article_html", link: link, author: list.author)]
    if list.continued_at
      more = link_to(t("ai_stock_picks.lists.continued"), list.continued_at, rel: "nofollow noopener")
      parts << t("ai_stock_picks.lists.continued_html", link: more)
    end
    safe_join(parts, tag.br)
  end

  def ai_pick_own_start(list)
    t("ai_stock_picks.lists.own_start", publisher: list.publisher, date: ai_pick_date(list.own_start))
  end

  # What a reader needs to know of how a list is counted, beyond the rules for all.
  def ai_pick_notes(outcome)
    list = outcome.list
    notes = list.named_as.map { |ours, theirs| t("ai_stock_picks.lists.named_as", ours: ours, theirs: theirs) }
    notes += { "assumed" => list.assumed, "of_two" => list.of_two }.filter_map do |key, symbols|
      t("ai_stock_picks.lists.#{key}", symbols: symbols.to_sentence) if symbols.any?
    end
    notes << ai_pick_own_start(list) if list.own_start
    notes << list.note.fetch(I18n.locale.to_s) if list.note
    notes << ai_pick_priced(outcome) if outcome.missing.any?
    notes
  end

  def ai_pick_priced(outcome)
    key = outcome.uncounted == :few_priced ? "priced_too_few" : "priced"
    t("ai_stock_picks.lists.#{key}", priced: outcome.priced.size, count: outcome.holdings.size)
  end
end
