# frozen_string_literal: true

# What a backtest's result is worth, in the sentences that its page and the AI assistants share.
module ArenaBacktestsHelper
  def arena_backtest_caveats = t(%w[hypothetical assumptions], scope: "arena.backtests")

  # All of them, in the order of the page.
  def arena_backtest_checks(page)
    [arena_backtest_verdict(page), arena_fall_verdict(page), arena_same_fall_check(page), *arena_verdict_checks(page),
     arena_late_starts(page), page.benchmark_note, arena_skipped_trades(page),
     arena_random_dates_check(page.random_dates)].compact
  end

  # Those under the verdict on the page.
  def arena_verdict_checks(page)
    [arena_even_split_check(page), arena_untouched_check(page), arena_late_assets(page.late_assets)].compact
  end

  def arena_backtest_verdict(page)
    return unless page.lead

    t(page.verdict, scope: "arena.backtests.verdict", stake: arena_money(Arena::Backtest::STAKE),
                    value: arena_money(page.final_value),
                    gap: arena_gap(page.final_value, page.benchmark_final_value),
                    asset: arena_held_name(page.benchmark_symbol), benchmark: arena_money(page.benchmark_final_value))
  end

  # The name that a sentence can hold, for the assets that have one.
  def arena_held_name(symbol) = Asset.named(symbol).name_in_text

  # What the final amounts hide, and what most rules change.
  def arena_fall_verdict(page)
    fall, held_fall = [page.max_drawdown, page.benchmark_max_drawdown].map { |pct| pct&.abs&.round }
    return unless fall&.positive? && held_fall

    outcome = { -1 => "smaller", 0 => "same", 1 => "larger" }.fetch(fall <=> held_fall)
    t(outcome, scope: "arena.backtests.fall", fall: arena_share(fall), held_fall: arena_share(held_fall),
               asset: arena_held_name(page.benchmark_symbol))
  end

  # Falling less is easy with less money in: docs/adr/0062-a-mix-that-fell-as-much.md.
  def arena_same_fall_check(page)
    verdict = page.same_fall_verdict or return
    mix = page.same_fall
    yearly = [mix.annual_return_pct, page.annual_return_pct]
    span, rates = yearly.all? ? ["a_year", yearly] : ["in_all", [mix.return_pct, page.total_return_pct]]
    mix_rate, own_rate = rates.map { |rate| arena_share(arena_rounded(rate.to_f, precision: 1), precision: 1) }
    [t(verdict, scope: "arena.backtests.same_fall.#{span}", share: arena_share(mix.shown_share_pct),
                asset: arena_held_name(page.benchmark_symbol), mix: mix_rate, own: own_rate),
     t("arena.backtests.same_fall.chosen_after")].join(" ")
  end

  def arena_even_split_check(page)
    return unless page.even_split_verdict

    fall = page.even_split_max_drawdown
    [t(page.even_split_verdict, scope: "arena.backtests.even_split", value: arena_money(page.even_split_final_value)),
     (t("arena.backtests.even_split.fall", fall: arena_share(fall.abs)) if fall)].compact.join(" ")
  end

  # Rebalancing is about the fall as much as the gain, and often costs some of the gain.
  def arena_untouched_check(page)
    alone = page.untouched or return
    t(alone.final_value > page.final_value ? :more : :less,
      scope: "arena.backtests.untouched",
      value: arena_money(alone.final_value), gap: arena_gap(alone.final_value, page.final_value),
      fall: arena_share(alone.max_drawdown.abs))
  end

  def arena_late_assets(late)
    return if late.empty?

    assets = late.map do |symbol, day|
      next t("arena.backtests.missing_asset", symbol: symbol) unless day

      t("arena.backtests.late_asset", symbol: symbol, date: arena_date(day, format: :long))
    end
    t("arena.backtests.late_assets", count: late.size, assets: assets.to_sentence)
  end

  # Rules that bought nothing in their first weeks end with the same amount whatever the start.
  def arena_late_starts(page)
    late = page.late_starts or return
    low, high = [late.low, late.high].map { |value| arena_money(value) }
    [t(low == high ? "alike" : "range", scope: "arena.backtests.late_starts", days: late.days, low: low, high: high),
     arena_late_starts_beside(late, page.benchmark_symbol),
     (t("arena.backtests.late_starts.far_apart") if late.far_apart?)].compact.join(" ")
  end

  def arena_random_dates_check(dates)
    return unless dates

    "#{t('arena.random_dates.line', draws: arena_count(Arena::RandomDatesService::DRAWS),
                                    share: arena_random_share(dates.random_beaten_pct))} " \
      "#{t(dates.verdict, scope: 'arena.random_dates.verdict')}"
  end

  # How many versions its author tried, and, for a result worth checking, what luck alone gives the best of them.
  def arena_versions_line(versions, owner:)
    return unless versions

    tried = t(owner ? "own" : "other", scope: "arena.versions.tried", number: arena_count(versions.count),
                                       asset: arena_versions_asset(versions.symbols))
    [tried, arena_versions_luck(versions)].compact.join(" ")
  end

  # In place of the general warning under the comparison with the test it was changed from.
  def arena_versions_comparison(versions)
    return t("arena.comparison.luck") unless versions

    [arena_versions_line(versions, owner: true), (t("arena.comparison.luck") unless versions.luck?)].compact.join(" ")
  end

  # Only the author reads when other tests were made, or which run showed the years.
  def arena_kept_years_line(kept_years, owner:)
    return unless kept_years

    who = owner ? "own" : "other"
    seen = arena_kept_years_seen(kept_years, who)
    settled = (t("arena.kept_years.settled") if owner && kept_years.shown_here? && !seen)
    [arena_kept_years_state(kept_years, who), settled, seen].compact.join(" ")
  end

  # Between a test and its run on the years it kept, for the author alone.
  def arena_kept_years_link(kept_years)
    other = kept_years.other or return
    link_to t(kept_years.shown_here? ? "kept_by" : "see", scope: "arena.kept_years"), arena_backtest_path(other)
  end

  def arena_skipped_trades(page)
    arena_counted("arena.backtests.summary.skipped", page.skipped_trades) if page.skipped_trades.positive?
  end

  private

  def arena_kept_years_seen(kept_years, who)
    return unless kept_years.seen_before?

    t(who, scope: "arena.kept_years.seen", date: arena_date(kept_years.seen_on.to_date, format: :long))
  end

  def arena_kept_years_state(kept_years, who)
    dates = { years: kept_years.years, from: arena_date(kept_years.from, format: :long),
              to: arena_date(kept_years.to, format: :long), end: arena_date(kept_years.kept.ends_on, format: :long) }
    return t(who, scope: "arena.kept_years.here", **dates) if kept_years.shown_here?

    shown = kept_years.shown
    return t(who, scope: "arena.kept_years.waiting", **dates) unless shown

    t(who, scope: "arena.kept_years.shown", **dates, date: arena_date(shown.created_at.to_date, format: :long))
  end

  # Rounded up, as an upper bound should be.
  def arena_versions_luck(versions)
    chance = versions.luck_pct&.ceil(1) or return
    chance = chance.ceil if chance >= 1
    t(chance >= 100 ? "almost_always" : "up_to", scope: "arena.versions.luck", number: arena_count(versions.count),
                                                 share: arena_random_share(versions.random_dates.random_beaten_pct),
                                                 chance: arena_share(chance, precision: chance < 1 ? 1 : 0))
  end

  def arena_versions_asset(symbols)
    symbols.one? ? arena_held_name(symbols.first) : t("arena.versions.assets", number: arena_count(symbols.size))
  end

  def arena_late_starts_beside(late, symbol)
    verdicts = late.verdicts or return
    key = verdicts.uniq.many? ? "sometimes" : verdicts.first
    t(key, scope: "arena.backtests.late_starts", count: verdicts.count(:ahead), total: late.count,
           asset: arena_held_name(symbol))
  end

  # Between the amounts as they are shown, so that the sentence adds up to the dollar.
  def arena_gap(one, other) = arena_money((one.round - other.round).abs)
end
