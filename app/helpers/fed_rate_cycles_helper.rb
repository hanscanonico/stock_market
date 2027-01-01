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
    sentences = [t("fed_rate_cycles.answer.latest.#{page.kind}_html", date: l(page.current.date, format: :long))]
    if (horizon = page.reached)
      sentences << fed_turn_earlier(page, horizon, lower: page.lower_at?(horizon)) << fed_turn_this_time(page, horizon)
    else
      sentences << fed_turn_so_far(page)
      sentences << fed_turn_earlier(page, :month, lower: false) if page.row(page.kind, :month).cases.total.positive?
    end
    sentences << fed_turn_later(page, page.later) if page.later
    safe_join(sentences, " ")
  end

  # What chance gives for the earlier turns' share on the latest one's side, at the longest horizon it reached.
  def fed_turn_chance(page)
    horizon = page.reached or return
    row = page.row(page.kind, horizon)
    chance = row.rise_chance or return

    side = chance.higher? ? "higher" : "lower"
    [t("fed_rate_cycles.answer.chance.#{side}", later: fed_turn_later_words(horizon),
                                                share: fed_turn_share(chance.share), count: row.cases.total),
     fed_turn_verdict(page, chance, row.cases.total),
     t("fed_rate_cycles.answer.few", count: row.cases.total)].join(" ")
  end

  # Shares of random groups in whole percents, or "under 1%": below that, one more close moves the tenths.
  def fed_turn_share(share)
    share < 1 ? t("fed_rate_cycles.answer.under_one") : whole_percent(share)
  end

  def fed_turn_last(page)
    decision = page.current
    t("fed_rate_cycles.now.turn.#{decision.kind}", date: l(decision.date, format: :long),
                                                   rate: fed_turn_rate(decision))
  end

  # [name, figure, what it rests on, class of the figure]
  def fed_turn_now(page)
    since = page.latest.since if page.started?
    [fed_turn_sessions_figure(page),
     [t("fed_rate_cycles.now.index"), article_percent(since), t("fed_rate_cycles.now.index_note"),
      article_change_class(since)],
     [t("fed_rate_cycles.now.rate"), fed_turn_rate(page.last_change),
      t("fed_rate_cycles.now.rate_note", date: fed_turn_day(page.last_change.date))]]
  end

  def fed_turn_missing(page)
    missing = page.missing
    return if missing.empty?

    t("fed_rate_cycles.now.missing", count: missing.size,
                                     dates: missing.map { fed_turn_day(it.date) }.to_sentence)
  end

  def fed_turn_under_way(page, kind)
    t("fed_rate_cycles.turns.under_way", date: fed_turn_day(page.current.date)) if kind == page.kind && !page.pending?
  end

  def fed_turn_sessions(count) = t("fed_rate_cycles.sessions", count: count)

  def fed_turn_reading(reading, name)
    [t("fed_rate_cycles.chart.session", count: reading.session),
     fed_turn_reading_line(reading, name),
     t("fed_rate_cycles.chart.middle", change: article_growth(reading.middle))]
  end

  # "1/6" fits the narrowest column; a screen reader hears the words.
  def fed_turn_count(cases)
    words = t("fed_rate_cycles.turns.of", rises: cases.rises, count: cases.total)
    fraction = "#{cases.rises}/#{cases.total}"
    safe_join([tag.span(fraction, aria: { hidden: true }), tag.span(words, class: "visually-hidden")])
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

  def fed_turn_reading_line(reading, name)
    return t("fed_rate_cycles.chart.awaited", name: name) unless reading.chosen

    t("fed_rate_cycles.chart.chosen", name: name, change: article_growth(reading.chosen))
  end

  def fed_turn_sessions_figure(page)
    name = t("fed_rate_cycles.now.sessions")
    return [name, "—", t("fed_rate_cycles.now.pending")] if page.pending?

    [name, number_with_delimiter(page.latest.sessions),
     t("fed_rate_cycles.now.sessions_note", date: fed_turn_day(page.as_of))]
  end

  # The earlier turns of the kind after +horizon+, on the side given, beside any day.
  def fed_turn_earlier(page, horizon, lower:)
    row = page.row(page.kind, horizon)
    side = lower ? "lower" : "higher"
    t("fed_rate_cycles.answer.earlier.#{page.kind}.#{side}",
      after: t("fed_rate_cycles.after.#{horizon}").upcase_first, count: row.cases.total, year: page.first_date.year,
      alike: lower ? row.cases.total - row.cases.rises : row.cases.rises,
      share: whole_percent(lower ? 100 - row.any.rise_share : row.any.rise_share),
      since: l(page.first_date, format: t("fed_rate_cycles.month")))
  end

  def fed_turn_this_time(page, horizon)
    change = page.change_at(page.latest, horizon)
    return t("fed_rate_cycles.answer.this_time.unchanged") if change.round(1).zero?

    side = change.negative? ? "lower" : "higher"
    side += "_too" if page.alike(horizon).positive?
    t("fed_rate_cycles.answer.this_time.#{side}", change: article_percent(change.abs, signed: false))
  end

  def fed_turn_so_far(page)
    return t("fed_rate_cycles.answer.pending") if page.pending?
    return t("fed_rate_cycles.answer.start", date: l(page.latest.date, format: :long)) unless page.started?

    latest = page.latest
    sessions = fed_turn_sessions(latest.sessions)
    return t("fed_rate_cycles.answer.so_far.unchanged", sessions: sessions) if latest.since.round(1).zero?

    t("fed_rate_cycles.answer.so_far.#{latest.since.negative? ? 'lower' : 'higher'}",
      sessions: sessions, change: article_percent(latest.since.abs, signed: false))
  end

  # ADR 0045 calls nothing special under its 20 cases; a rare share here is set beside the page's other questions.
  def fed_turn_verdict(page, chance, cases)
    return t("fed_rate_cycles.answer.chance.common") unless chance.rare?
    return t("fed_rate_cycles.answer.chance.rare_many") if cases >= MarketEvents::AnswerService::FEWEST_CASES
    return t("fed_rate_cycles.answer.chance.rare") unless page.luck

    t("fed_rate_cycles.answer.chance.rare_among", questions: page.questions, luck: whole_percent(page.luck))
  end

  def fed_turn_later(page, horizon)
    row = page.row(page.kind, horizon)
    t("fed_rate_cycles.answer.later.#{page.kind}_html", after: t("fed_rate_cycles.after.#{horizon}").upcase_first,
                                                        rises: row.cases.rises, count: row.cases.total,
                                                        any: market_event_rises(row.any))
  end

  def fed_turn_later_words(horizon) = t("fed_rate_cycles.later.#{horizon}")
end
