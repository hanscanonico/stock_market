# frozen_string_literal: true

module FirstPurchasesRounds
  # A week on record that +agent+ started on +monday+ with +model+, made +real+ % and would have made +kept+ % on its
  # first purchases. +later+: whether it traded after its first day.
  def round_with_first_purchases(agent, monday, real:, kept:, later: true, model: "claude-opus-5-5")
    round = create(:arena_round, :on_record, agent: agent, day: monday, return_pct: real,
                                             final_value: 100_000 + (real * 1_000), kept_value: 100_000 + (kept * 1_000))
    create(:arena_trade, round: round, executed_on: round.started_on)
    create(:arena_trade, round: round, side: "sell", executed_on: round.started_on + 2) if later
    create(:arena_decision, agent: agent, as_of: round.started_on, model: model)
    round
  end

  # A week each, from Monday 2026-11-02 on. +results+ are [real, kept]: a round that made what its first purchases
  # would have traded only on its first day.
  def play_rounds(agent, results, model:, from: 0)
    results.each_with_index.map do |(real, kept), i|
      round_with_first_purchases(agent, Date.new(2026, 11, 2) + (7 * (from + i)), real: real, kept: kept,
                                                                                  later: real != kept, model: model)
    end
  end
end

RSpec.configure { |config| config.include FirstPurchasesRounds }
