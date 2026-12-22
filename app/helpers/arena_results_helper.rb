# frozen_string_literal: true

module ArenaResultsHelper
  def arena_finished_round_path(horizon, ends_on)
    arena_result_path(horizon.dasherize, ends_on.iso8601)
  end

  # The days actually played: a round closes at the first price after its last day.
  def arena_period(round)
    same_year = round.started_on.year == round.closed_on.year
    t("arena.results.period", from: l(round.started_on, format: same_year ? t("arena.results.day") : :session),
                              to: l(round.closed_on, format: :session))
  end

  def arena_result_summary(round)
    t("arena.results.summary", count: round.beaten_count, entrants: round.entries.size, **arena_winner(round))
  end

  def arena_last_result(round)
    t("arena.results.last", period: arena_period(round), **arena_winner(round))
  end

  def arena_no_result_text(results)
    return t("arena.results.empty") if results.first_end.nil?

    t("arena.results.first_end", date: l(results.first_end, format: :session))
  end

  def arena_round_step(round, direction)
    ends_on = round.public_send(:"#{direction}_ends_on")
    return tag.span if ends_on.nil?

    link_to t("arena.results.#{direction}"), arena_finished_round_path(round.horizon, ends_on)
  end

  private

  def arena_winner(round)
    winner = round.winner
    { winner: winner.agent.name, return: arena_pct(winner.return_pct),
      benchmark: arena_pct(winner.benchmark_return_pct) }
  end
end
