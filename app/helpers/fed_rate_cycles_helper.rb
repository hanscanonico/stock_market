# frozen_string_literal: true

module FedRateCyclesHelper
  def fed_turn_horizon(horizon) = t("fed_rate_cycles.horizons.#{horizon}")
  def fed_turn_day(date) = l(date, format: t("fed_rate_cycles.day"))

  def fed_turn_rate(decision, joiner: "\u2060")
    rate_text(decision.rate, FedMeetings.range_width_on(decision.date), joiner: joiner)
  end

  def fed_turn_seo(page)
    unless page.result
      return { title: t("fed_rate_cycles.title"),
               description: t("fed_rate_cycles.llms_txt.description") }
    end

    year = page.first_date.year
    { title: t("fed_rate_cycles.seo.title", year: year), share_card: "fed_rate_cycles",
      description: t("fed_rate_cycles.seo.description", year: year) }
  end

  def fed_turn_answer(page)
    latest = page.latest
    kind = latest.kind
    sentences = [t("fed_rate_cycles.answer.latest.#{kind}_html", date: l(latest.decision.date, format: :long))]
    sentences.concat(page.reached ? fed_turn_reached(page, page.reached) : [fed_turn_so_far(latest)])
    sentences << fed_turn_later(page, page.later) if page.later
    safe_join(sentences, " ")
  end

  # What chance gives for the share on the latest turn's side, at the longest horizon it reached.
  def fed_turn_chance(page)
    horizon = page.reached or return
    row = page.row(page.latest.kind, horizon)
    chance = row.rise_chance or return

    side = chance.higher? ? "higher" : "lower"
    [t("fed_rate_cycles.answer.chance.#{side}", later: fed_turn_later_words(horizon),
                                                share: market_event_share(chance), count: row.cases.total),
     t("fed_rate_cycles.answer.chance.#{chance.rare? ? 'rare' : 'common'}"),
     t("fed_rate_cycles.answer.few", count: page.turns(page.latest.kind).size)].join(" ")
  end

  def fed_turn_last(page)
    decision = page.latest.decision
    t("fed_rate_cycles.now.turn.#{decision.kind}", date: l(decision.date, format: :long),
                                                   rate: fed_turn_rate(decision))
  end

  # [name, figure, what it rests on, class of the figure]
  def fed_turn_now(page)
    latest = page.latest
    [[t("fed_rate_cycles.now.sessions"), number_with_delimiter(latest.sessions),
      t("fed_rate_cycles.now.sessions_note", date: fed_turn_day(page.as_of))],
     [t("fed_rate_cycles.now.index"), article_percent(latest.since), t("fed_rate_cycles.now.index_note"),
      article_change_class(latest.since)],
     [t("fed_rate_cycles.now.rate"), fed_turn_rate(page.last_change),
      t("fed_rate_cycles.now.rate_note", date: fed_turn_day(page.last_change.date))]]
  end

  def fed_turn_missing(page)
    missing = page.missing
    return if missing.empty?

    t("fed_rate_cycles.now.missing", count: missing.size,
                                     dates: missing.map { fed_turn_day(it.date) }.to_sentence)
  end

  def fed_turn_sessions(count) = t("fed_rate_cycles.sessions", count: count)

  def fed_turn_reading(reading, name)
    [t("fed_rate_cycles.chart.session", count: reading.session),
     t("fed_rate_cycles.chart.chosen", name: name, change: article_growth(reading.chosen)),
     t("fed_rate_cycles.chart.middle", change: article_growth(reading.middle))]
  end

  def fed_turn_rule(page)
    first = page.first_turn
    t("fed_rate_cycles.rule.turn.#{first.kind}", first: l(first.date, format: :long),
                                                 before: l(page.first_change.date, format: :long))
  end

  def fed_turn_sources(page)
    links = page.sources.zip(t("fed_rate_cycles.rule.source_names")).map do |url, name|
      link_to(name, url, rel: "noopener", target: "_blank")
    end
    t("fed_rate_cycles.rule.sources_html", lists: to_sentence(links))
  end

  # The recessions that the first cuts of 2001 and 2007 came before.
  def fed_turn_note(kind)
    return unless kind == :cut

    t("fed_rate_cycles.turns.recessions_html",
      nber: link_to("NBER", FedRateCycles::IndexPage::RECESSIONS, rel: "noopener", target: "_blank"))
  end

  def fed_turn_reading_notes(page)
    [t("fed_rate_cycles.reading.few", raised: page.turns(:raised).size, cut: page.turns(:cut).size),
     t("fed_rate_cycles.reading.chance"), t("fed_rate_cycles.reading.other_causes"),
     t("fed_rate_cycles.reading.prices_only")]
  end

  private

  def fed_turn_reached(page, horizon)
    latest = page.latest
    change = page.change_at(latest, horizon)
    side = change.negative? ? "lower" : "higher"
    row = page.row(latest.kind, horizon)
    any = side == "lower" ? 100 - row.any.rise_share : row.any.rise_share
    [t("fed_rate_cycles.answer.at.#{side}", later: fed_turn_later_words(horizon),
                                            change: article_percent(change.abs, signed: false)),
     t("fed_rate_cycles.answer.alike.#{latest.kind}.#{side}", after: t("fed_rate_cycles.after.#{horizon}"),
                                                              count: page.alike(horizon), total: row.cases.total,
                                                              year: page.first_date.year),
     t("fed_rate_cycles.answer.any", since: l(page.first_date, format: t("fed_rate_cycles.month")),
                                     share: whole_percent(any))]
  end

  def fed_turn_so_far(latest)
    side = latest.since.negative? ? "lower" : "higher"
    t("fed_rate_cycles.answer.so_far.#{side}", sessions: fed_turn_sessions(latest.sessions),
                                               change: article_percent(latest.since.abs, signed: false))
  end

  def fed_turn_later(page, horizon)
    kind = page.latest.kind
    row = page.row(kind, horizon)
    t("fed_rate_cycles.answer.later.#{kind}_html", after: t("fed_rate_cycles.after.#{horizon}").upcase_first,
                                                   rises: row.cases.rises, count: row.cases.total,
                                                   any: market_event_rises(row.any))
  end

  def fed_turn_later_words(horizon) = t("fed_rate_cycles.later.#{horizon}")
end
