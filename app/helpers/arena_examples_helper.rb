# frozen_string_literal: true

module ArenaExamplesHelper
  def arena_examples_answer(page)
    study = page.on_stocks
    return t("arena.examples.lead", stake: arena_money(Arena::Backtest::STAKE)) unless study

    "#{t(study.verdict, scope: 'arena.examples.verdicts')} #{arena_buy_and_hold_answer(study)}"
  end

  def arena_test_method
    t("arena.examples.method.rules", stake: arena_money(Arena::Backtest::STAKE), cost: arena_charged("stock"))
  end

  def arena_example_line(example)
    t(example.benchmark_value ? "arena.examples.line" : "arena.examples.line_alone",
      stake: arena_money(Arena::Backtest::STAKE), value: arena_money(example.final_value),
      from: arena_date(example.starts_on), to: arena_date(example.ends_on),
      asset: (arena_held_name(example.benchmark_symbol) if example.benchmark_value),
      benchmark: arena_money(example.benchmark_value))
  end

  # The result, then how often the strategy was right, or what it is while a rate would mislead.
  def arena_example_description(page)
    detail = arena_win_rate_sentence(page.result.trade_record) || page.lead
    "#{arena_example_line(page.result.backtest)} #{detail}"
  end

  # What the preview of a shared link says: the result, once there is one.
  def arena_backtest_description(page)
    return t("seo.alpha_arena.backtest_description") unless page.status_succeeded?

    "#{arena_example_line(page.backtest)} #{t('arena.backtests.show.shared_note')}"
  end

  # Only beside simply holding: never a result alone.
  def arena_backtest_share_picture(page)
    SharePictures::BacktestPicture.new(backtest: page.backtest) if page.status_succeeded? && page.benchmark?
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

  def arena_stance(stance) = arena_stance_words(stance, :short)

  # Beside a test's figures, where "in cash" would leave open whose.
  def arena_last_trade(stance) = arena_stance_words(stance, :last_trade)

  # The day of the test says little beside an answer at a newer price.
  def arena_stance_now(page)
    return arena_stance_sentence(page.stance, on: page.result.data_through) unless page.now&.answer

    "#{arena_stance(page.stance).upcase_first}."
  end

  def arena_stance_sentence(stance, on:)
    t(arena_stance_key(stance), scope: "arena.stance.sentence", on: arena_date(on),
                                since: stance.since && arena_date(stance.since))
  end

  # A run's own page: the public one for an example or a classic strategy.
  def arena_run_path(backtest)
    return arena_example_path(**backtest.example.path_params) if backtest.example
    return arena_classic_path(backtest.classic) if backtest.classic

    arena_backtest_path(backtest, anchor: "rounds")
  end

  def arena_start_link(point, form)
    text, path = if form == :agent
                   [t("arena.starting_points.start"), new_arena_agent_path(template: point.key)]
                 else
                   [t("arena.examples.offer.button"), new_arena_backtest_path(template: point.key, anchor: "rules")]
                 end
    link_to words_on(point.name, text), path, class: "btn btn-outline btn-sm"
  end

  def arena_starting_chart_words(point)
    { title: growth_chart_title(arena_money(Arena::Backtest::STAKE)), label: arena_example_line(point.test),
      names: [point.name, arena_asset_label(point.test.benchmark_symbol)] }
  end

  def arena_starting_facts(test)
    t("arena.starting_points.facts", dates: arena_backtest_window(test), drop: arena_share(test.max_drawdown_pct),
                                     held_drop: arena_share(test.benchmark_max_drawdown_pct),
                                     held: arena_held_name(test.benchmark_symbol))
  end

  private

  def arena_win_rate_sentence(record)
    return unless record&.enough?

    t(record.days_invested_pct ? "single" : "list", scope: "arena.trade_record.sentence",
                                                    share: arena_share(record.win_rate_pct),
                                                    closed: arena_count(record.closed_trades_count),
                                                    invested: arena_share(record.days_invested_pct))
  end

  def arena_stance_words(stance, form)
    t(arena_stance_key(stance), scope: ["arena.stance", form], since: stance.since && arena_date(stance.since))
  end

  def arena_stance_key(stance)
    return :untraded unless stance.since

    stance.held ? :held : :cash
  end
end
