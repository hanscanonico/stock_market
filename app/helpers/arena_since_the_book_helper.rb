# frozen_string_literal: true

module ArenaSinceTheBookHelper
  SCOPE = "arena.since_the_book"

  # How many did better than the S&P 500 since their text, then before it, as the counts stand.
  def arena_since_the_book_answer(page)
    since = arena_book_tally("since", page.measured_since, page.since_count(:ahead), page.since_count(:level))
    measured = page.measured_before
    return since if measured.empty?

    "#{since} #{arena_book_tally('before', measured, page.before_count(:ahead), page.before_count(:level))}"
  end

  def arena_book_tally(part, rows, ahead, level)
    arena_book_count(part, ahead, rows.size, level: level, only: rows.first&.book&.name)
  end

  # "none of the 8", "2 of the 8" or "all 8", then those about level with it, if any; too soon to tell with none
  # measured, and the strategy named when it is the only one.
  def arena_book_count(part, count, total, level:, only: nil)
    return t("#{SCOPE}.#{part}.too_soon") if total.zero?
    return arena_book_only(part, only, count, level) if total == 1

    kind = { 0 => "none", total => "all" }.fetch(count, "some")
    level_text = level.zero? ? "" : t("#{SCOPE}.#{part}.level", count: level)
    t("#{SCOPE}.#{part}.#{kind}", count: count, total: total, level: level_text)
  end

  # Credit first: those that did better than a plain mix that fell as much, then those about level with one. Nil
  # when none made less than the S&P 500 while falling less, the only ones that a mix is set beside.
  def arena_book_mixes(page)
    ahead, level, behind = %i[ahead level behind].map { |verdict| page.beside_mix(verdict).map { |row| row.book.name } }
    return if [ahead, level, behind].all?(&:empty?)

    sentences = [ahead.any? ? arena_book_names("mixes.ahead", ahead) : t("#{SCOPE}.mixes.none")]
    sentences << arena_book_names("mixes.level", level) if level.any?
    safe_join(sentences, " ")
  end

  def arena_book_only(part, name, count, level)
    verdict = { [1, 0] => "ahead", [0, 1] => "level" }.fetch([count, level], "behind")
    t("#{SCOPE}.#{part}.only.#{verdict}", name: name)
  end

  def arena_book_names(key, names) = t("#{SCOPE}.#{key}", count: names.size, names: names.to_sentence)

  # A year, to the tenth of a point and signed: "+7.2%".
  def arena_book_rate(pct) = signed_change(pct, precision: 1)

  def arena_book_share(pct) = arena_share(arena_rounded(pct, precision: 1), precision: 1)
  def arena_book_fall(pct) = arena_share(pct.round)
  def arena_book_month(date) = l(date, format: t("#{SCOPE}.month_format"))

  # The text, linked, and its authors: "Dual Momentum Investing, Gary Antonacci, November 2014".
  def arena_book_source(book)
    t("#{SCOPE}.source_html", title: link_to(tag.cite(book.source.title), book.source.url, rel: "noopener"),
                              authors: book.source.authors, month: arena_book_month(book.published_on))
  end

  def arena_book_span(part)
    t("#{SCOPE}.parts.span", from: arena_book_month(part.counted_from), to: arena_book_month(part.last_on))
  end

  def arena_book_test_path(book) = arena_classic_path(book.test)

  # What a part made a year against the S&P 500, or why there is no such part.
  def arena_book_before(split)
    return tag.span(t("#{SCOPE}.table.funds_after"), class: "font-sans") if split.funds_after_book?
    return tag.span(t("#{SCOPE}.table.too_short"), class: "font-sans") if split.too_short?

    arena_book_rates(split.before)
  end

  # Why a part has no figures: too few years before the text, funds that came later, or too little time since.
  def arena_book_missing(name, split) = name == :before ? arena_book_before(split) : arena_book_since(split)

  def arena_book_since(split)
    return tag.span(t("#{SCOPE}.table.too_recent"), class: "font-sans") if split.too_recent?

    arena_book_rates(split.since)
  end

  def arena_book_falls(part)
    return t("#{SCOPE}.table.no_mix") if part.nil?

    held = arena_book_held(arena_book_fall(part.held_max_drawdown_pct))
    safe_join([arena_book_fall(part.max_drawdown_pct), held], " ")
  end

  def arena_book_rates(part)
    safe_join([tag.span(arena_book_rate(part.annual_return_pct), class: arena_return_class(part.annual_return_pct)),
               arena_book_held(arena_book_rate(part.held_annual_return_pct))], " ")
  end

  # The S&P 500's figure under the strategy's, named for a screen reader and in the table's note for the eye.
  def arena_book_held(figure)
    name = tag.span("#{t("#{SCOPE}.parts.held")} ", class: "visually-hidden")
    tag.span(class: "block text-xs text-muted") { safe_join([name, figure]) }
  end

  # Beside a strategy that made less than holding and fell less, in the words of a test's page.
  def arena_book_mix_cell(part)
    return t("#{SCOPE}.table.no_mix") if part&.mix_share_pct.nil?

    safe_join([arena_book_rate(part.mix_annual_return_pct),
               tag.span(t("#{SCOPE}.table.mix_share", share: arena_share(part.mix_share_pct)),
                        class: "block text-xs text-muted")], " ")
  end

  def arena_book_mix_sentence(part)
    return if part&.mix_verdict.nil?

    t(part.mix_verdict, scope: "arena.backtests.same_fall.a_year", share: arena_share(part.mix_share_pct),
                        asset: arena_held_name(Arena::Benchmark::SYMBOL),
                        mix: arena_book_share(part.mix_annual_return_pct),
                        own: arena_book_share(part.annual_return_pct))
  end

  # The line that a strategy's own page gives it.
  def arena_book_line(row)
    since = row.since
    key = row.split.funds_after_book? ? "later" : "since"
    t("#{SCOPE}.line.#{key}_html", title: tag.cite(row.book.source.title),
                                   month: arena_book_month(row.book.published_on),
                                   start: arena_book_month(since.counted_from),
                                   own: arena_book_rate(since.annual_return_pct),
                                   held: arena_book_rate(since.held_annual_return_pct),
                                   link: link_to(t("#{SCOPE}.line.link"), arena_since_the_book_path))
  end

  def arena_book_chart_words(row, chart)
    last = chart.points.last
    marked = chart.marked_point
    label = t("#{SCOPE}.chart.label", name: row.book.name, from: arena_book_month(chart.points.first.date),
                                      last: arena_book_lead(last.value), date: l(last.date, format: :long))
    label = "#{label} #{t("#{SCOPE}.chart.at_book", lead: arena_book_lead(marked.value))}" if marked
    readings = chart.readings.map do |point|
      [point.across, 0, [l(point.date, format: t("#{SCOPE}.short_month_format")), arena_book_lead(point.value)]]
    end
    { label: label, readings: readings }
  end

  # The lines across a chart: "-20%", "0%", "+50%" from level.
  def arena_book_level(value) = arena_signed(value - Charts::Lead::LEVEL) { |gap| arena_share(gap) }

  # 112 as "12% ahead of the S&P 500", 61 as "39% behind".
  def arena_book_lead(value)
    gap = (value - Charts::Lead::LEVEL).round
    return t("#{SCOPE}.chart.level") if gap.zero?

    t("#{SCOPE}.chart.#{gap.positive? ? 'ahead' : 'behind'}", gap: arena_share(gap.abs))
  end
end
