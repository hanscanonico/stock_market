# frozen_string_literal: true

# What a backtest's result is worth, in the sentences that its page and the AI assistants share.
module ArenaBacktestsHelper
  def arena_backtest_verdict(page)
    return page.benchmark_note unless page.lead

    t(page.verdict, scope: "arena.backtests.verdict", stake: arena_money(Arena::Backtest::STAKE),
                    value: arena_money(page.final_value), gap: arena_money(page.lead.abs),
                    symbol: page.benchmark_symbol, benchmark: arena_money(page.benchmark_final_value))
  end

  def arena_even_split_check(page)
    return unless page.even_split_verdict

    t(page.even_split_verdict, scope: "arena.backtests.even_split", value: arena_money(page.even_split_final_value))
  end

  def arena_random_dates_check(dates)
    "#{t('arena.random_dates.line', draws: arena_count(Arena::RandomDatesService::DRAWS),
                                    share: arena_random_share(dates.random_beaten_pct))} " \
      "#{t(dates.verdict, scope: 'arena.random_dates.verdict')}"
  end

  def arena_skipped_trades(page)
    arena_counted("arena.backtests.summary.skipped", page.skipped_trades) if page.skipped_trades.positive?
  end
end
