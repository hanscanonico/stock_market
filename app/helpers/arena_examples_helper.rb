# frozen_string_literal: true

module ArenaExamplesHelper
  def arena_example_line(example)
    t(example.benchmark_value ? "arena.examples.line" : "arena.examples.line_alone",
      stake: arena_money(Arena::Backtest::STAKE), value: arena_money(example.final_value),
      from: arena_date(example.starts_on), to: arena_date(example.ends_on),
      symbol: example.benchmark_symbol, benchmark: arena_money(example.benchmark_value))
  end

  # The result, then how often the strategy was right, or what it is while a rate would mislead.
  def arena_example_description(page)
    detail = arena_win_rate_sentence(page.result.trade_record) || page.lead
    "#{arena_example_line(page.result.backtest)} #{detail}"
  end

  # What the preview of a shared link says: the result, once there is one.
  def arena_backtest_description(page)
    return t("arena.backtests.new.intro") unless page.status_succeeded?

    "#{arena_example_line(page.backtest)} #{t('arena.backtests.show.shared_note')}"
  end

  def arena_single_result(result)
    value = arena_money(result.final_value)
    path = arena_example_path(**result.example.path_params)
    shown = result.beat_holding? ? "arena-beat-holding" : nil
    return tag.span(value, class: shown) if current_page?(path)

    label = "#{result.example.name}: #{value}"
    label = t("arena.examples.single.winner", result: label) if shown
    link_to value, path, class: shown, aria: { label: label }
  end

  # "73%" and what it counts, or "3 of 4" while a rate would mislead.
  def arena_win_rate(record)
    counts = { won: arena_count(record.winning_trades_count), closed: arena_count(record.closed_trades_count) }
    return [arena_share(record.win_rate_pct), t("arena.trade_record.won_of", **counts)] if record.enough?

    [t("arena.trade_record.few", **counts), t("arena.trade_record.few_note", count: record.closed_trades_count)]
  end

  def arena_win_rates_answer(rates)
    most, least = rates.extremes
    often, seldom = rates.tallies
    sentences = []
    sentences << arena_win_rate_extremes(most, least) if most
    sentences.push(t("arena.trade_record.often", **often), t("arena.trade_record.seldom", **seldom)) if often
    sentences.join(" ")
  end

  def arena_stance(stance)
    t(arena_stance_key(stance), scope: "arena.stance.short", since: stance.since && arena_date(stance.since))
  end

  def arena_stance_sentence(stance, on:)
    t(arena_stance_key(stance), scope: "arena.stance.sentence", on: arena_date(on),
                                since: stance.since && arena_date(stance.since))
  end

  # The test a trailing stop changed the most, one way or the other; nil if it never did.
  def arena_stop_extreme(extreme, pair)
    return unless pair

    t("arena.stop_loss.trailing.#{extreme}_html",
      test: link_to(pair.example.name, arena_example_path(**pair.example.path_params)),
      stopped: arena_money(pair.stopped.became), plain: arena_money(pair.plain.became))
  end

  # A run's own page: the public one for an example.
  def arena_run_path(backtest)
    return arena_example_path(**backtest.example.path_params) if backtest.example

    arena_backtest_path(backtest, anchor: "rounds")
  end

  private

  def arena_win_rate_sentence(record)
    return unless record&.enough?

    t(record.days_invested_pct ? "single" : "list", scope: "arena.trade_record.sentence",
                                                    share: arena_share(record.win_rate_pct),
                                                    closed: arena_count(record.closed_trades_count),
                                                    invested: arena_share(record.days_invested_pct))
  end

  def arena_win_rate_extremes(most, least)
    t("arena.trade_record.answer", stake: arena_money(Arena::Backtest::STAKE),
                                   most: most.template.name, most_share: arena_share(most.trade_record.win_rate_pct),
                                   most_value: arena_money(most.final_value), least: least.template.name,
                                   least_share: arena_share(least.trade_record.win_rate_pct),
                                   least_value: arena_money(least.final_value))
  end

  def arena_stance_key(stance)
    return :untraded unless stance.since

    stance.held ? :held : :cash
  end
end
