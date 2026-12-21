# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Replay::Run do
  def round(snapshots, final_value: nil)
    round = Arena::Round.new(agent: Arena::Agent.new, horizon: "week", started_on: snapshots.keys.first,
                             starting_cash: 100_000, status: final_value ? "settled" : "open", final_value: final_value)
    snapshots.each { |date, value| round.snapshots.build(date: date, total_value: value) }
    Arena::Replay::RoundResult.from(round)
  end

  describe "#equity" do
    it "rolls each round's value onto the growth of the settled rounds before it" do
      d1 = Date.new(2025, 1, 3)
      d2 = Date.new(2025, 1, 6)
      d3 = Date.new(2025, 1, 7)
      first = round({ d1 => 100_000, d2 => 110_000 }, final_value: 110_000)
      second = round({ d2 => 99_900, d3 => 120_000 })

      equity = described_class.new(rounds: [first, second], skips: {}, data_through: d3, even_split: nil,
                                   late_starts: {}).equity

      expect(equity).to eq([[d1, 100_000], [d2, 109_890], [d3, 132_000]])
    end
  end
end
