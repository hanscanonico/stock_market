# frozen_string_literal: true

# The sentences about the Claude agents, on their page, the home page and the instrument pages.
module ArenaClaudeHelper
  # "Claude Opus 5.6" for claude-opus-5-6.
  def arena_model_name(id)
    brand, family, *version = id.split("-")
    "#{brand.capitalize} #{family.capitalize} #{version.join('.')}"
  end

  def arena_claude_standing(standings)
    t("arena.claude.running.ahead", count: standings.ahead, models: standings.models.size,
                                    date: l(standings.benchmark_row.since, format: :session),
                                    horizon: t("arena.horizons.#{standings.selected_horizon}").downcase)
  end

  # The page's answer in a few sentences, also its search description.
  def arena_claude_record(page)
    return t("arena.claude.waiting") unless page.finished?

    [t("arena.claude.verdict.#{page.verdict}"),
     t("arena.claude.record", date: l(page.since, format: :session), count: page.claude.finished,
                              beaten: page.claude.beaten),
     (arena_claude_baseline(page.baseline) if page.baseline)].compact.join(" ")
  end

  def arena_claude_baseline(random)
    t("arena.claude.baseline", beaten: random.beaten, finished: random.finished)
  end

  # The same answer for a reader who may not know what Claude is, on the home page.
  def arena_claude_answer(page)
    [t("arena.claude.verdict.#{page.verdict}"),
     t("homepage.claude.record", beaten: page.claude.beaten, finished: page.claude.finished),
     (arena_claude_baseline(page.baseline) if page.baseline)].compact.join(" ")
  end

  def arena_purchases_summary(page)
    record = page.purchases
    sentences = [arena_counted("arena.claude.purchases.count", record.bought, date: l(record.since, format: :session)),
                 arena_counted("arena.claude.purchases.measured", record.measured),
                 arena_counted("arena.claude.purchases.beat", record.beat, share: arena_share(record.beat_pct)),
                 t("arena.claude.purchases.average", change: arena_pct(record.change),
                                                     benchmark: arena_pct(record.benchmark))]
    random = page.random_purchases.beat_pct
    sentences << t("arena.claude.purchases.random", share: arena_share(random)) if random
    sentences.join(" ")
  end

  def arena_agreement_summary(agreement)
    sentences = [t("arena.claude.agreement.summary", count: agreement.models,
                                                     together: arena_share(agreement.together.beat_pct),
                                                     alone: arena_share(agreement.alone.beat_pct))]
    sentences << t("arena.claude.agreement.chance") if agreement.within_chance?
    sentences.join(" ")
  end

  def arena_agreement_label(agreement, row)
    key = row == agreement.together ? "all" : "some"
    t("arena.claude.agreement.#{key}", count: row.models)
  end

  def arena_claude_dataset(page)
    since = page.purchases.since
    dataset_json_ld(name: t("arena.claude.dataset.name"), url: arena_claude_url, file_url: arena_claude_purchases_url,
                    description: t("arena.claude.dataset.description", date: arena_date(since)),
                    coverage: "#{since.iso8601}/..", variables: t("arena.claude.dataset.variables"))
  end

  def claude_picks_summary(picks)
    record = picks.purchases
    sentences = [t("assets.show.claude_picks.lead")]
    if picks.held_on
      sentences << t("assets.show.claude_picks.held", date: arena_date(picks.held_on), count: picks.held,
                                                      total: picks.agents_count)
    end
    sentences << t("assets.show.claude_picks.bought", count: record.bought,
                                                      date: record.since && arena_date(record.since))
    if record.measured.positive?
      sentences << t("assets.show.claude_picks.change", change: arena_pct(record.change),
                                                        benchmark: arena_pct(record.benchmark))
      currency = picks.foreign_currency
      sentences << t("assets.show.claude_picks.currency", currency: currency) if currency
    end
    sentences.join(" ")
  end
end
