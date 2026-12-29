# frozen_string_literal: true

module ArenaRecordHelper
  def arena_record_summary(record)
    sentences = [t("arena.record.total", date: arena_date(record.since), rounds: record.rounds_count,
                                         share: arena_share(record.beaten_pct)),
                 t("arena.record.ahead", count: record.ahead.size, strategies: record.tallies.size),
                 arena_random_record(record)]
    sentences.compact.join(" ")
  end

  def arena_record_answer(record)
    [t("arena.record.answer", count: record.ahead.size, strategies: record.tallies.size),
     arena_random_record(record)].compact.join(" ")
  end

  def arena_random_record(record)
    return unless (random = record.baseline)

    t("arena.record.random", beaten: random.beaten, finished: random.finished)
  end

  # The question, while no price of the S&P 500 answers it.
  def arena_ai_chart_title(chart)
    return t("arena.ai_chart.title") unless chart.ahead

    date = arena_date(chart.since)
    return t("arena.ai_chart.all_ahead", date: date) if chart.ahead == chart.models

    t("arena.ai_chart.ahead", count: chart.ahead, models: chart.models, date: date)
  end

  def arena_ai_chart_reading(chart)
    behind = t("arena.ai_chart.behind_random", count: chart.behind_random) if chart.behind_random
    rolled = chart.ahead ? t("arena.ai_chart.rolled") : t("arena.ai_chart.subtitle", date: arena_date(chart.since))
    [behind, rolled].compact.join(" ")
  end

  # A question without an answer yet: no price of the S&P 500, or an agent still in cash while it hasn't moved.
  def arena_curve_title(page)
    gap = page.market ? page.record.final_value.round - page.market.final_value.round : 0
    return t("arena.agent.equity") if gap.zero?

    t("arena.agent.curve.#{gap.positive? ? 'ahead' : 'behind'}", name: page.agent.name,
                                                                 date: arena_date(page.record.points.first.first))
  end

  # Dated, as the figures under it can follow current prices.
  def arena_curve_reading(page)
    own = page.record
    market = page.market
    became = t("arena.agent.curve.became", date: arena_date(own.points.last.first), value: arena_money(own.final_value))
    fall = t("arena.agent.curve.fall", fall: arena_pct(own.max_drawdown))
    if market
      beside = t("arena.agent.curve.market", value: arena_money(market.final_value))
      fall = t("arena.agent.curve.falls", fall: arena_pct(own.max_drawdown), market: arena_pct(market.max_drawdown))
    end
    [became, beside, fall, (arena_outage_note(page.outage) if page.outage)].compact.join(" ")
  end

  # The figures so far, for search engines. A frame has no head to put them in.
  def arena_home_description(leaderboard)
    record = leaderboard.record unless turbo_frame_request?
    return t("seo.alpha_arena.description") unless record&.any?

    t("seo.alpha_arena.answer", share: arena_share(record.beaten_pct))
  end

  def arena_results_description(record)
    return t("arena.results.seo.description") unless record.any?

    t("arena.results.seo.answer", rounds: record.rounds_count, date: arena_date(record.since),
                                  share: arena_share(record.beaten_pct))
  end
end
