# frozen_string_literal: true

# What a backtest's result is worth, in the sentences that its page and the AI assistants share.
module ArenaBacktestsHelper
  def arena_backtest_caveats = t(%w[hypothetical assumptions], scope: "arena.backtests")

  # All of them, in the order of the page.
  def arena_backtest_checks(page)
    [arena_backtest_verdict(page), *arena_verdict_checks(page), arena_late_starts(page.late_starts),
     page.benchmark_note, arena_skipped_trades(page), arena_random_dates_check(page.random_dates)].compact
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
  def arena_held_name(symbol) = t("arena.examples.assets.#{symbol.downcase}.in_text", default: symbol)

  def arena_even_split_check(page)
    return unless page.even_split_verdict

    fall = page.even_split_max_drawdown
    [t(page.even_split_verdict, scope: "arena.backtests.even_split", value: arena_money(page.even_split_final_value)),
     (t("arena.backtests.even_split.fall", fall: arena_pct(fall), own_fall: arena_pct(page.max_drawdown)) if fall)]
      .compact.join(" ")
  end

  # Rebalancing is about the fall as much as the gain, and often costs some of the gain.
  def arena_untouched_check(page)
    alone = page.untouched or return
    t(alone.final_value > page.final_value ? :more : :less,
      scope: "arena.backtests.untouched",
      value: arena_money(alone.final_value), gap: arena_gap(alone.final_value, page.final_value),
      fall: arena_pct(alone.max_drawdown), own_fall: arena_pct(page.max_drawdown))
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
  def arena_late_starts(late)
    return unless late

    low, high = late.values_at(:low, :high).map { |value| arena_money(value) }
    return t("arena.backtests.late_starts_alike", days: late[:days], amount: low) if low == high

    t("arena.backtests.late_starts", days: late[:days], low: low, high: high)
  end

  def arena_random_dates_check(dates)
    return unless dates

    "#{t('arena.random_dates.line', draws: arena_count(Arena::RandomDatesService::DRAWS),
                                    share: arena_random_share(dates.random_beaten_pct))} " \
      "#{t(dates.verdict, scope: 'arena.random_dates.verdict')}"
  end

  def arena_skipped_trades(page)
    arena_counted("arena.backtests.summary.skipped", page.skipped_trades) if page.skipped_trades.positive?
  end

  private

  # Between the amounts as they are shown, so that the sentence adds up to the dollar.
  def arena_gap(one, other) = arena_money((one.round - other.round).abs)
end
