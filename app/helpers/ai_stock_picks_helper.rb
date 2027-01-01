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
    return unless year

    standing = AiStockPicks::IndexPage.standing(year.stock, year.index)
    t("ai_stock_picks.answer.year.#{standing}_html", **ai_pick_figures(year))
  end

  def ai_pick_now(page)
    now = page.summary_of(:now)
    name = page.most_named
    text = t("ai_stock_picks.answer.now.text_html", name: page.name_in_text(name.symbol), named: name.count,
                                                    total: page.list_count, **ai_pick_figures(now))
    safe_join([text, t("ai_stock_picks.answer.now.#{AiStockPicks::IndexPage.standing(now.stock, now.nasdaq)}")], " ")
  end

  def ai_pick_recent(page)
    recent = page.recent_summary
    return unless recent && page.summary_of(AiStockPicks::IndexPage::ANSWER)

    t("ai_stock_picks.answer.recent.#{page.slowed? ? 'fewer' : 'as_many'}_html",
      lists: ai_pick_lists(recent.count), ahead: t("ai_stock_picks.answer.recent.ahead", count: recent.ahead),
      ahead_of_nasdaq: t("ai_stock_picks.answer.recent.ahead_of_nasdaq", count: recent.ahead_of_nasdaq))
  end

  def ai_pick_figures(summary)
    { lists: ai_pick_lists(summary.count), stock: ai_pick_change(summary.stock), index: ai_pick_change(summary.index),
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
    takeover = page.takeover(holding.symbol)
    priced = holding.growth ? "priced" : "no_price"
    parts << if takeover then t("ai_stock_picks.lists.bought_out.#{priced}", date: ai_pick_date(takeover.closed_on))
             elsif holding.growth.nil? then t("ai_stock_picks.lists.no_price")
             end
    parts.compact.join(", ")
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
    if outcome.missing.any?
      notes << t("ai_stock_picks.lists.priced", priced: outcome.priced.size, count: outcome.holdings.size)
    end
    notes
  end
end
