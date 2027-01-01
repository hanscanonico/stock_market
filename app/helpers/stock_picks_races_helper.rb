# frozen_string_literal: true

module StockPicksRacesHelper
  def race_date(date) = l(date, format: :session)
  def race_change(change) = article_percent(change&.round(1))

  def race_results_text(page)
    lines = page.headline.map do |row|
      t("stock_picks_races.line_result", name: page.line_name(row.line), change: race_change(row.change))
    end.to_sentence
    return t("stock_picks_races.final", previous: page.year - 1, year: page.year, lines: lines) if page.finished?

    t("stock_picks_races.so_far", count: page.sessions, date: race_date(page.as_of), lines: lines)
  end

  def race_leader_text(page)
    row = page.leader
    return unless row&.beaten_share

    t("stock_picks_races.leader", name: page.line_name(row.line), share: whole_percent(row.beaten_share))
  end

  def race_luck_text(page)
    draws = page.draws
    key = page.finished? ? "luck_final" : "luck"
    t("stock_picks_races.#{key}", low: race_change(draws.low), high: race_change(draws.high),
                                  middle: race_change(draws.middle))
  end

  # Who published a list and when, or how a rule chooses.
  def race_source(line, page)
    return race_list_source(line.list) if line.list

    sector = line.holdings.first&.symbol
    t("stock_picks_races.rules.#{line.kind}", previous: page.year - 1, year: page.year,
                                              name: (t("stock_picks_races.sectors.#{sector}") if sector))
  end

  def race_list_source(list)
    date = race_date(list.published_on)
    text = if list.chosen_by
             t("stock_picks_races.sources.ai_list", publisher: list.publisher, ai: list.chosen_by, date: date)
           elsif list.author
             t("stock_picks_races.sources.list_by", author: list.author, publisher: list.publisher, date: date)
           else
             t("stock_picks_races.sources.list", publisher: list.publisher, date: date)
           end
    safe_join([text, " ", race_article_link(list), (race_read_at(list) if list.read_at.any?), *race_classes(list)]
                .compact)
  end

  def race_classes(list)
    assumed = list.read_at.any? ? "assumed_read" : "assumed"
    { assumed => list.assumed, "of_two" => list.of_two }.filter_map do |key, symbols|
      " #{t("stock_picks_races.sources.#{key}", symbols: symbols.to_sentence)}" if symbols.any?
    end
  end

  def race_article_link(list)
    key = list.reprinted_on ? "reprint_html" : "article_html"
    t("stock_picks_races.sources.#{key}", link: link_to(t("stock_picks_races.sources.article"), list.url,
                                                        rel: "nofollow noopener"), site: list.reprinted_on)
  end

  def race_read_at(list)
    links = list.read_at.map { |url| link_to(URI(url).host.delete_prefix("www."), url, rel: "nofollow noopener") }
    key = list.paywalled ? "paywalled_html" : "read_at_html"
    safe_join([" ", t("stock_picks_races.sources.#{key}", links: safe_join(links, ", "))])
  end

  # The stocks a line counts at an older close, or can't value yet.
  def race_late_note(line, page)
    late = line.late.map { "#{page.name_of(it.symbol)} (#{race_date(it.late_on)})" }
    waiting = line.waiting.map { page.name_of(it.symbol) }
    notes = [(t("stock_picks_races.late", stocks: late.to_sentence) if late.any?),
             (t("stock_picks_races.waiting", stocks: waiting.to_sentence) if waiting.any?)].compact
    tag.p(notes.join(" "), class: "period-table-note") if notes.any?
  end

  def race_path(year) = year == StockPicksRaces.current_year ? stock_picks_race_path : stock_picks_race_year_path(year)

  def race_ranked_note(page)
    key, values = page.ranked_note
    return unless key

    tag.p(t("stock_picks_races.#{key}", **values, date: race_date(values[:date])), class: "text-muted text-sm mt-2")
  end
end
