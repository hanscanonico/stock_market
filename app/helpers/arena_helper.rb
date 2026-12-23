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

  # Rules that bought nothing in their first weeks end with the same amount whatever the start.
  def arena_late_starts(late)
    low, high = late.values_at(:low, :high).map { |value| arena_money(value) }
    return t("arena.backtests.late_starts_alike", days: late[:days], amount: low) if low == high

    t("arena.backtests.late_starts", days: late[:days], low: low, high: high)
  end

  def arena_count(value) = number_with_delimiter(value, delimiter: t("articles.data.format.delimiter"))

  # A sentence that agrees with +count+ and writes it out as %{number}.
  def arena_counted(key, count, **) = t(key, count: count, number: arena_count(count), **)

  # Shares and native prices, beside amounts in dollars.
  def arena_quantity(value)
    number_with_precision(value, precision: 4, strip_insignificant_zeros: true, delimiter: ",")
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
    arena_plain_number(rule.finite_threshold)
  end

  # 10 and not 10.0; a text that isn't a number comes back as typed.
  def arena_plain_number(value)
    value.is_a?(Float) && value == value.to_i ? value.to_i : value
  end

  # "Trades stocks. Buys when ... and ..." for the pages that show a user's own strategy.
  def arena_rulebook_sentences(rulebook)
    [t("arena.rulebook.trades", universe: arena_rulebook_universe(rulebook)),
     arena_buy_sentence(rulebook),
     arena_sell_sentence(rulebook),
     *arena_limit_sentences(rulebook),
     (t("arena.rulebook.ranks.#{rulebook.rank_by}") unless rulebook.symbols.one?)].compact
  end

  def arena_rulebook_universe(rulebook)
    return rulebook.symbols.to_sentence if rulebook.symbols.any?

    rulebook.category ? category_display_name(rulebook.category) : t("arena.rulebook.any_category")
  end

  def arena_buy_sentence(rulebook)
    t("arena.rulebook.buys", rules: arena_rule_list(rulebook.buy, "and"))
  end

  def arena_horizon_links(agents)
    safe_join(agents.map do |agent|
      link_to t("arena.horizons.#{agent.horizon}"), alpha_arena_agent_path(agent.slug), class: "nowrap"
    end, " · ")
  end

  # "Bought WDC · Sold DIS", each with a link. A text read away from the site needs whole addresses.
  def arena_decided_trades(trades_by_side, only_path: true)
    return t("arena.agent.decisions.no_trade") if trades_by_side.empty?

    safe_join(Arena::Trade::SIDES.filter_map { |side| arena_side_trades(side, trades_by_side[side], only_path) }, " · ")
  end

  private

  def arena_side_trades(side, trades, only_path)
    return if trades.nil?

    links = trades.map(&:asset).uniq.map do |asset|
      link_to(asset.symbol, instrument_url(symbol: asset.symbol, only_path: only_path),
              class: "font-mono font-semibold")
    end
    t("arena.agent.decisions.#{side}_html", assets: safe_join(links, ", "))
  end

  def arena_sell_sentence(rulebook)
    return t("arena.rulebook.sells_by_default") if rulebook.sells_by_default?

    t("arena.rulebook.sells", rules: arena_rule_list(rulebook.sell, "or")) if rulebook.sell.any?
  end

  # One for the limits measured from the price paid, one for the limit measured from the peak.
  def arena_limit_sentences(rulebook)
    limits = rulebook.limits.transform_values do |percent|
      number_with_precision(percent, precision: 2, strip_insignificant_zeros: true)
    end
    [limits.except(:trailing_stop), limits.slice(:trailing_stop)].compact_blank.map do |group|
      t("arena.rulebook.limits.#{group.keys.join('_and_')}", **group)
    end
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
