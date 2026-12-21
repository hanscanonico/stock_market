# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::EquityCurve do
  let(:monday) { Date.new(2026, 11, 2) }

  describe ".by_agent" do
    let(:agent) { create(:arena_agent) }

    before do
      settled = create(:arena_round, :settled, agent: agent, started_on: monday, final_value: 110_000)
      create(:arena_snapshot, round: settled, date: monday, total_value: 99_900)
      create(:arena_snapshot, round: settled, date: monday + 7, total_value: 110_000)
      current = create(:arena_round, agent: agent, started_on: monday + 7)
      create(:arena_snapshot, round: current, date: monday + 7, total_value: 99_000)
      create(:arena_snapshot, round: current, date: monday + 8, total_value: 105_000)
    end

    it "rolls each settled round's growth into the next, the new round's value winning on the roll day" do
      curve = described_class.by_agent([agent.id]).fetch(agent.id)

      expect(curve).to eq([[monday, 99_900], [monday + 7, 108_900], [monday + 8, 115_500]])
    end

    it "keeps the growth of the rounds before +since+" do
      curve = described_class.by_agent([agent.id], since: monday + 8).fetch(agent.id)

      expect(curve).to eq([[monday + 8, 115_500]])
    end

    it "loads any number of agents in the same number of queries" do
      others = create_list(:arena_agent, 3).each { |other| create(:arena_snapshot, round: create(:arena_round, agent: other)) }

      one = count_queries { described_class.by_agent([agent.id]) }
      all = count_queries { described_class.by_agent([agent.id, *others.map(&:id)]) }

      expect(all).to eq(one)
    end
  end

  describe ".max_drawdown_pct" do
    it "is the deepest fall from the highest value before it" do
      points = [100, 120, 90, 130, 110].each_with_index.map { |value, day| [monday + day, value.to_d] }

      expect(described_class.max_drawdown_pct(points)).to eq(-25.0)
    end

    it "is zero for a curve that never falls" do
      expect(described_class.max_drawdown_pct([[monday, 100.to_d], [monday + 1, 101.to_d]])).to eq(0.0)
    end

    it "is unknown for a single point" do
      expect(described_class.max_drawdown_pct([[monday, 100.to_d]])).to be_nil
    end
  end
end
