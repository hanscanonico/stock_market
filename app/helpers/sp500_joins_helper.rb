# frozen_string_literal: true

module Sp500JoinsHelper
  STUDY = "https://www.nber.org/papers/w30748"

  def sp500_join_change(growth, precision: 0, signed: true)
    article_percent(growth && growth_percent(growth), precision: precision, signed: signed)
  end

  def sp500_join_share(share) = article_share(share * 100)
  def sp500_join_points(points) = article_percent(points.round, precision: 0, unit: false)
  def sp500_join_distance(points) = article_number(points.abs.round, precision: 0)
  def sp500_join_day(date) = l(date, format: t("sp500_joins.list.day"))

  def sp500_join_answer(page)
    before = page.horizon_of(:before)
    after = page.horizon_of(Sp500Joins::IndexPage::ANSWER)
    return t("sp500_joins.answer.none") unless before && after

    key = before.line.middle > after.line.middle ? "before_html" : "plain_html"
    answer = t("sp500_joins.answer.#{key}", count: before.line.count, before: sp500_join_rise(before.line.middle),
                                            before_index: sp500_join_change(before.index, signed: false),
                                            after: sp500_join_rise(after.line.middle),
                                            ahead: sp500_join_share(after.line.ahead),
                                            earlier: sp500_join_share(after.earlier.ahead))
    safe_join([answer, sp500_join_alike(page)].compact, " ")
  end

  def sp500_join_rise(growth, precision: 0, count: 1)
    change = article_percent(growth_percent(growth).abs, signed: false, precision: precision)
    t("sp500_joins.answer.#{growth < 1 ? 'fell' : 'rose'}", count: count, change: change)
  end

  def sp500_join_alike(page)
    return unless page.alike && (chance = page.alike_chance)

    explains = page.alike_explains
    rest = t("sp500_joins.answer.rest.#{explains.in?(%i[part none]) ? 'left' : 'difference'}")
    safe_join([t("sp500_joins.answer.alike.#{explains || :even}", alike: sp500_join_share(page.alike.ahead)),
               t("sp500_joins.answer.chance.#{chance}", rest: rest)], " ")
  end

  def sp500_join_class(latest, date)
    t("sp500_joins.latest.text", year: latest.year, count: latest.count, date: l(date, format: :session),
                                 standing: t("sp500_joins.latest.standing", count: latest.ahead))
  end

  def sp500_join_lead(page, found)
    lead = found.so_far.lead * 100
    t("sp500_joins.latest.#{lead.round.negative? ? 'behind' : 'ahead'}",
      name: page.name_of(found.symbol), points: sp500_join_distance(lead), count: lead.abs.round)
  end

  def sp500_join_horizon(key) = t("sp500_joins.horizons.names.#{key}")

  def sp500_join_missing(page)
    reasons = page.missing.map { |reason, count| t("sp500_joins.missing.reasons.#{reason}", count: count) }
    t("sp500_joins.missing.text", count: page.missing.values.sum, total: page.addition_count,
                                  reasons: reasons.to_sentence(locale: I18n.locale))
  end

  def sp500_join_reading(point)
    [sp500_join_months(point.months),
     t("sp500_joins.chart.middle", lead: article_percent(point.middle, precision: 0)),
     t("sp500_joins.chart.band", low: article_percent(point.low, precision: 0),
                                 high: article_percent(point.high, precision: 0))]
  end

  def sp500_join_months(months)
    return t("sp500_joins.chart.joined") if months.zero?

    t("sp500_joins.chart.#{months.negative? ? 'before' : 'after'}", count: months.abs)
  end

  def sp500_join_name(page, symbol)
    name = page.name_of(symbol)
    page.priced?(symbol) ? link_to(name, instrument_path(symbol)) : name
  end

  def sp500_join_replaced(page, change)
    return unless change.left

    t("sp500_joins.list.replaced_html", name: page.name_of(change.left), why: t("sp500_joins.list.why.#{change.why}"))
  end
end
