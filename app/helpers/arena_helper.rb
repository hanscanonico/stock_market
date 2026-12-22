# frozen_string_literal: true

module ArenaHelper
  def arena_return_class(value)
    rounded = arena_rounded(value)
    return "" if rounded.nil? || rounded.zero?

    rounded.negative? ? "text-error" : "text-success"
  end

  # Signed, so a gain reads as one without its colour.
  def arena_pct(value)
    arena_signed(value) { |rounded| number_to_percentage(rounded, precision: 2) }
  end

  # The gap between two returns, in percentage points.
  def arena_points(value)
    arena_signed(value) { |rounded| t("arena.points", value: number_with_precision(rounded, precision: 2)) }
  end

  def arena_money(value)
    value ? number_to_currency(value, precision: 0) : "—"
  end

  def arena_rank(round, cohort_sizes)
    return "—" if round.rank.nil?

    t("arena.agent.track_record.rank_of", rank: round.rank, count: cohort_sizes[round.ends_on])
  end

  def arena_beaten_note(agent_page)
    return if agent_page.settled_count.zero?

    t("arena.agent.beaten", count: agent_page.beaten_count, settled: agent_page.settled_count)
  end

  # What a search result says of an agent: its strategy, then its round against the S&P 500.
  def arena_agent_description(agent_page)
    if agent_page.edge
      result = t("seo.alpha_arena.agent_result", return: arena_pct(agent_page.current_return),
                                                 benchmark: arena_pct(agent_page.benchmark_return),
                                                 date: l(agent_page.round.started_on, format: :session))
    end
    [agent_page.strategy_description, result, t("seo.alpha_arena.agent_note")].compact.join(" ")
  end

  def arena_standing(agent_page)
    t(agent_page.edge ? "against" : "alone", scope: "arena.standing", value: arena_money(agent_page.current_value),
                                             return: arena_pct(agent_page.current_return),
                                             benchmark: arena_pct(agent_page.benchmark_return))
  end

  def arena_benchmark_note(page, value)
    "#{page.benchmark_symbol}: #{arena_pct(value)}" if value
  end

  def arena_category_options
    [[t("arena.rulebook.any_category"), ""]] +
      Arena::Rulebook::CATEGORIES.map { |category| [category_display_name(category), category] }
  end

  def arena_asset_options(assets)
    assets.map { |asset| [arena_asset_name(asset), asset.symbol] }
  end

  def arena_asset_name(asset) = "#{asset.processed_name} (#{asset.symbol})"

  def arena_ranking_options
    Arena::Rulebook::RANKINGS.map { |key| [t("arena.rulebook.form.rankings.#{key}"), key] }
  end

  # For a number input, which reads neither a French comma nor a needless ".0" well.
  def arena_threshold_value(rule)
    number = rule.finite_threshold
    number && number == number.to_i ? number.to_i : number
  end

  # "Trades stocks. Buys when ... and ..." for the pages that show a user's own strategy.
  def arena_rulebook_sentences(rulebook)
    [t("arena.rulebook.trades", universe: arena_rulebook_universe(rulebook)),
     arena_buy_sentence(rulebook),
     arena_sell_sentence(rulebook),
     (t("arena.rulebook.ranks.#{rulebook.rank_by}") unless rulebook.symbols.one?)].compact
  end

  def arena_rulebook_universe(rulebook)
    return rulebook.symbols.to_sentence if rulebook.symbols.any?

    rulebook.category ? category_display_name(rulebook.category) : t("arena.rulebook.any_category")
  end

  def arena_buy_sentence(rulebook)
    t("arena.rulebook.buys", rules: arena_rule_list(rulebook.buy, "and"))
  end

  # The page's answer in a few sentences, also its search description.
  def arena_claude_record(page)
    return t("arena.claude.waiting") unless page.finished?

    sentences = [t("arena.claude.verdict.#{page.verdict}"),
                 t("arena.claude.record", date: l(page.since, format: :session), count: page.claude.finished,
                                          beaten: page.claude.beaten)]
    if page.baseline
      sentences << t("arena.claude.baseline", beaten: page.baseline.beaten, finished: page.baseline.finished)
    end
    sentences.join(" ")
  end

  def arena_purchases_summary(page)
    record = page.purchases
    sentences = [t("arena.claude.purchases.count", date: l(record.since, format: :session), count: record.bought),
                 t("arena.claude.purchases.measured", count: record.measured),
                 t("arena.claude.purchases.beat", count: record.beat, share: arena_share(record.beat_pct)),
                 t("arena.claude.purchases.average", change: arena_pct(record.change),
                                                     benchmark: arena_pct(record.benchmark))]
    random = page.random_purchases.beat_pct
    sentences << t("arena.claude.purchases.random", share: arena_share(random)) if random
    sentences.join(" ")
  end

  # Describes the file to Google Dataset Search.
  def arena_claude_dataset(page)
    json_ld("@context" => "https://schema.org", "@type" => "Dataset",
            "name" => t("arena.claude.dataset.name"),
            "description" => t("arena.claude.dataset.description", date: arena_date(page.purchases.since)),
            "url" => arena_claude_url,
            "creator" => { "@type" => "Organization", "name" => SeoHelper::SITE_NAME, "url" => SeoHelper::SITE_URL },
            "isAccessibleForFree" => true,
            "temporalCoverage" => "#{page.purchases.since.iso8601}/..",
            "variableMeasured" => t("arena.claude.dataset.variables"),
            "distribution" => [{ "@type" => "DataDownload", "encodingFormat" => "text/csv",
                                 "contentUrl" => arena_claude_purchases_url }])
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

  def arena_share(value) = number_to_percentage(value, precision: 0)

  def arena_horizon_links(agents)
    safe_join(agents.map do |agent|
      link_to t("arena.horizons.#{agent.horizon}"), alpha_arena_agent_path(agent.slug), class: "nowrap"
    end, " · ")
  end

  # "Bought WDC · Sold DIS", each with a link.
  def arena_decided_trades(trades_by_side)
    return t("arena.agent.decisions.no_trade") if trades_by_side.empty?

    safe_join(Arena::Trade::SIDES.filter_map { |side| arena_side_trades(side, trades_by_side[side]) }, " · ")
  end

  private

  def arena_side_trades(side, trades)
    return if trades.nil?

    links = trades.map(&:asset).uniq.map do |asset|
      link_to(asset.symbol, instrument_path(symbol: asset.symbol), class: "font-mono font-semibold")
    end
    t("arena.agent.decisions.#{side}_html", assets: safe_join(links, ", "))
  end

  def arena_sell_sentence(rulebook)
    return t("arena.rulebook.sells_by_default") if rulebook.sell.empty?

    t("arena.rulebook.sells", rules: arena_rule_list(rulebook.sell, "or"))
  end

  def arena_rule_list(rules, word)
    joiner = " #{t("arena.rulebook.#{word}")} "
    rules.map { |rule| alert_condition_summary(rule) }.join(joiner)
  end

  def arena_signed(value)
    rounded = arena_rounded(value)
    return "—" if rounded.nil?

    "#{'+' if rounded.positive?}#{yield rounded}"
  end

  # Adding 0 turns a negative zero into a plain one.
  def arena_rounded(value)
    value && (value.round(2) + 0)
  end
end
