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

  describe ".annual_return_pct" do
    it "compounds the stake over the years between the first and last day" do
      expect(described_class.annual_return_pct([[Date.new(2024, 1, 1), 100_000.0], [Date.new(2026, 1, 1), 121_000.0]])).to eq(9.99)
    end

    it "gives the same from the decimals of the database" do
      points = [[Date.new(2024, 1, 1), 100_000.to_d], [Date.new(2026, 1, 1), BigDecimal("121000.004")]]

      expect(described_class.annual_return_pct(points)).to be_a(Float).and eq(9.99)
    end

    it "is unknown under a year, for a single point and once everything is lost" do
      aggregate_failures do
        expect(described_class.annual_return_pct([[monday, 100_000.0], [monday + 364, 121_000.0]])).to be_nil
        expect(described_class.annual_return_pct([[monday, 100_000.0]])).to be_nil
        expect(described_class.annual_return_pct([[monday, 100_000.0], [monday + 800, 0.0]])).to be_nil
      end
    end
  end

  describe ".yearly_returns" do
    it "measures each year from the last value of the year before, the first from the stake" do
      points = [[Date.new(2024, 11, 4), 99_900.0], [Date.new(2024, 12, 31), 110_000.0], [Date.new(2025, 6, 2), 50_000.0],
                [Date.new(2025, 12, 31), 99_000.0], [Date.new(2026, 1, 2), 108_900.0]]

      expect(described_class.yearly_returns(points)).to eq(2024 => 10.0, 2025 => -10.0, 2026 => 10.0)
    end

    it "reads the days of a stored test, which are text" do
      points = [["2024-11-04", 99_900.0], ["2024-12-31", 110_000.0], ["2025-12-31", 99_000.0]]

      expect(described_class.yearly_returns(points)).to eq(2024 => 10.0, 2025 => -10.0)
    end
  end

  describe ".month_end_values" do
    it "keeps the last value of each month, whether the days are dates or text" do
      days = { "2026-10-30" => 100.0, "2026-10-31" => 101.5, "2026-11-02" => 90.0, "2026-12-01" => 95.0, "2026-12-24" => 97.0 }

      expect([days, days.transform_keys(&:to_date)].map { described_class.month_end_values(it.to_a) }).to all(eq([101.5, 90.0, 97.0]))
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
