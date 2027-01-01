# frozen_string_literal: true

module WarsAndAttacksHelper
  def war_name(event) = t("wars_and_attacks.events.#{event.key}")
  def war_names(cases) = cases.map { war_name(it.event) }.to_sentence
  def war_horizon(row) = t("wars_and_attacks.horizons.#{row.horizon}")
  def war_sessions(count) = t("wars_and_attacks.sessions", count: count)
  def war_day(date) = l(date, format: t("wars_and_attacks.cases.day"))
  def war_growth(growth, precision: 1) = article_percent(growth && ((growth - 1) * 100), precision: precision)
  def war_share(chance) = chance ? market_event_share(chance) : "—"
  def war_count(value) = value ? number_with_delimiter(value.round) : "—"

  def war_seo(page)
    unless page.result
      return { title: t("wars_and_attacks.title"),
               description: t("wars_and_attacks.llms_txt.description") }
    end

    year = page.first_date.year
    { title: t("wars_and_attacks.seo.title", year: year), share_card: "wars_and_attacks",
      description: t("wars_and_attacks.seo.description", count: page.cases.size, year: year) }
  end

  def war_answer(page)
    year = page.first_date.year
    sentences = WarsAndAttacks::IndexPage::ANSWERED.map do |horizon|
      row = page.row(horizon)
      t("wars_and_attacks.answer.#{horizon}_html", rises: row.cases.rises, total: row.cases.total, year: year,
                                                   any: market_event_rises(row.any))
    end
    safe_join([*sentences, (t("wars_and_attacks.answer.alike") if war_alike?(page))].compact, " ")
  end

  # Whether chance gives easily the gaps of the answered horizons.
  def war_alike?(page)
    chances = WarsAndAttacks::IndexPage::ANSWERED.map { page.row(it).rise_chance }
    chances.all? && chances.none?(&:rare?)
  end

  def war_chances(page) = WarsAndAttacks::IndexPage::ANSWERED.filter_map { war_chance(page, it) }

  # What chance gives for the share higher after +horizon+, nil with too few cases.
  def war_chance(page, horizon)
    row = page.row(horizon)
    chance = row.rise_chance or return

    side = chance.higher? ? "higher" : "lower"
    [t("wars_and_attacks.answer.chance.#{side}", later: t("wars_and_attacks.answer.later.#{horizon}"),
                                                 share: market_event_share(chance), count: row.cases.total),
     t("wars_and_attacks.answer.chance.#{chance.rare? ? 'rare' : 'common'}")].join(" ")
  end

  def war_latest(page)
    latest = page.latest
    t("wars_and_attacks.chart.latest", date: war_day(latest.date), as_of: war_day(latest.line_end),
                                       sessions: war_sessions(page.latest_sessions),
                                       change: article_percent(page.latest_change * 100))
  end

  def war_reading_notes(page)
    count = page.cases.size
    [t("wars_and_attacks.reading.few", count: count, points: grouped_number(100.0 / count, precision: 1)),
     t("wars_and_attacks.reading.overlap", overlapping: page.overlapping),
     t("wars_and_attacks.reading.other_causes"), *war_calendar_notes(page),
     *war_under_way_note(page),
     t("wars_and_attacks.reading.prices_only")]
  end

  def war_under_way_note(page)
    under_way = page.under_way
    t("wars_and_attacks.reading.under_way", count: under_way.size, names: war_names(under_way)) if under_way.any?
  end

  def war_calendar_notes(page)
    saturdays = page.before_lost_saturdays
    closed = page.after_closed_days.map { [war_name(it.event), war_day(it.next_date)] }
    [(t("wars_and_attacks.reading.saturdays", names: war_names(saturdays)) if saturdays.any?),
     *closed.map { |name, date| t("wars_and_attacks.reading.closed", name: name, date: date) }].compact
  end

  def war_dataset(page)
    dataset_json_ld(name: t("wars_and_attacks.file.name"), description: t("wars_and_attacks.file.description"),
                    url: wars_and_attacks_url, file_url: war_list_file_url,
                    coverage: "#{page.first_date.iso8601}/#{page.as_of.iso8601}",
                    variables: t("wars_and_attacks.file.variables"))
  end

  def war_case_note(found)
    t("wars_and_attacks.cases.note", on: war_day(found.event.on), start: war_day(found.date))
  end

  def war_figure_name(figure)
    t("wars_and_attacks.year.names.#{figure.name}", size: article_share(-WarsAndAttacks::CasesService::DEEP_FALL))
  end

  def war_figure(figure, value)
    case figure.name
    when :low then article_percent(value)
    when :deep then article_share(value)
    else war_count(value)
    end
  end

  def war_figure_class(figure, value) = (article_change_class(value) if figure.name == :low)

  def war_reading(reading, name)
    [t("wars_and_attacks.chart.session", count: reading.session),
     t("wars_and_attacks.chart.chosen", name: name, change: war_growth(reading.chosen)),
     t("wars_and_attacks.chart.middle", change: war_growth(reading.middle))]
  end

  def war_left_out_line(event)
    t("wars_and_attacks.rule.left_out_line", name: war_name(event), on: war_day(event.on),
                                             lists: event.lists.map(&:publisher).to_sentence)
  end

  def war_list_line(page, list)
    link = link_to(list.publisher, list.url, rel: "noopener", target: "_blank")
    published = l(list.published, format: t("wars_and_attacks.rule.month"))
    events = t("wars_and_attacks.rule.events", count: page.named_by(list))
    safe_join([link, ", ", t("wars_and_attacks.rule.list", title: list.title, published: published, count: events)])
  end
end
