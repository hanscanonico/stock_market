# frozen_string_literal: true

module ArenaResultsHelper
  def arena_finished_round_path(horizon, ends_on)
    arena_result_path(horizon.dasherize, ends_on.iso8601)
  end

  # The days actually played: a round closes at the first price after its last day.
  def arena_period(round) = arena_dates(round.started_on, round.closed_on)

  def arena_dates(from, to)
    format = from.year == to.year ? t("arena.results.day") : :session
    t("arena.results.period", from: arena_date(from, format: format), to: arena_date(to))
  end

  def arena_backtest_window(backtest) = arena_dates(backtest.starts_on, backtest.ends_on).upcase_first

  # What tells a test from another under its name or its strategy.
  def arena_backtest_line(backtest)
    recipe = backtest.recipe
    recipe ? arena_recipe_summary(recipe) : (backtest.strategy_label if backtest.name)
  end

  # Next to a test that paid nothing to trade, which flatters it.
  def arena_costs_badge(backtest)
    tag.span(t("arena.backtests.show.frictionless"), class: "badge badge-warning") if backtest.frictionless?
  end

  def arena_backtest_status(backtest)
    tag.span(t("arena.backtests.statuses.#{backtest.display_status}"), class: "badge")
  end

  def arena_date(date, format: :session) = written_date(date, format: format)

  def arena_result_summary(round)
    [arena_winner_sentence(round), arena_beaten_sentence(round)].compact.join(" ")
  end

  def arena_last_result(round)
    t("arena.results.last", horizon: t("arena.horizons.#{round.horizon}"), period: arena_period(round),
                            result: arena_winner_sentence(round))
  end

  # What sets a round apart from a normal one.
  def arena_round_flags(round)
    { began_late: round.began_late?, paused: round.outage, closed_late: round.closed_late?,
      provisional: round.provisional? }.select { |_flag, applies| applies }.keys
  end

  # In a few words for the list of rounds (+flags+), or in full sentences (+notes+).
  def arena_round_remarks(round, scope)
    dates = { started_on: arena_date(round.started_on), due_on: arena_date(round.due_on),
              ends_on: arena_date(round.ends_on), **arena_outage_dates(round.outage) }
    arena_round_flags(round).map { |flag| t(flag, scope: "arena.results.#{scope}", **dates) }
  end

  def arena_outage_note(outage)
    t("arena.results.notes.paused", **arena_outage_dates(outage))
  end

  def arena_no_result_text(results)
    return t("arena.results.empty") if results.first_end.nil?

    t("arena.results.first_end", date: arena_date(results.first_end))
  end

  def arena_round_step(round, direction)
    ends_on = round.public_send(:"#{direction}_ends_on")
    return tag.span if ends_on.nil?

    link_to t("arena.results.#{direction}"), arena_finished_round_path(round.horizon, ends_on)
  end

  private

  def arena_outage_dates(outage)
    return {} if outage.nil?

    { from: arena_date(outage.from), to: arena_date(outage.to), days: outage.days }
  end

  # A late joiner is compared from its own first day, which the sentence has to say.
  def arena_winner_sentence(round)
    winner = round.winner
    kind = if winner.benchmark_return_pct.nil? then :unmatched
           elsif round.joined_late?(winner) then :late
           else :whole
           end
    t(kind, scope: "arena.results.winner", winner: winner.agent.name, return: arena_pct(winner.return_pct),
            benchmark: arena_pct(winner.benchmark_return_pct), date: arena_date(winner.started_on))
  end

  def arena_beaten_sentence(round)
    return if round.entries.one? || round.winner.benchmark_return_pct.nil?

    t("arena.results.beaten", count: round.beaten_count, entrants: round.entries.size)
  end
end
