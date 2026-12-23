# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Round do
  describe ".on_record" do
    let(:agent) { create(:arena_agent, horizon: "month") }

    it "keeps the finished rounds that were played from their first day, in the order asked for" do
      full = [2, 1].map { |ago| create(:arena_round, :on_record, agent: agent, day: Date.new(2026, 12, 1) << ago) }
      create(:arena_round, :on_record, agent: agent, day: Date.new(2026, 9, 1), started_on: Date.new(2026, 9, 7))
      create(:arena_round, :on_record, agent: agent, day: Date.new(2026, 8, 1), benchmark_return_pct: nil)
      create(:arena_round, agent: agent, started_on: Date.new(2026, 12, 1), ends_on: Date.new(2026, 12, 31))

      expect(agent.rounds.order(started_on: :desc).on_record).to eq(full.reverse)
    end

    it "is empty until a round has finished" do
      create(:arena_round, agent: agent)

      expect(described_class.on_record.group(:arena_agent_id).count).to eq({})
    end
  end

  describe "#settle!" do
    it "records the return net of starting cash and marks the round settled" do
      round = create(:arena_round, starting_cash: 100_000)

      round.settle!(final_value: 110_000)

      expect(round.return_pct).to eq(10)
      expect(round.final_value).to eq(110_000)
      expect(round).to be_status_settled
    end

    it "records a loss as a negative return" do
      round = create(:arena_round, starting_cash: 100_000)

      round.settle!(final_value: 95_000)

      expect(round.return_pct).to eq(-5)
    end

    it "treats zero starting cash as a zero return" do
      round = create(:arena_round, starting_cash: 0)

      round.settle!(final_value: 0)

      expect(round.return_pct).to eq(0)
    end

    it "clamps an astronomically large positive return instead of raising" do
      round = create(:arena_round, starting_cash: 100_000)

      round.settle!(final_value: BigDecimal("159_000_000_000"))

      expect(round.return_pct).to eq(Arena::Round::RETURN_PCT_LIMIT)
      expect(round).to be_status_settled
    end

    it "clamps an astronomically large negative return instead of raising" do
      round = create(:arena_round, starting_cash: 100_000)

      round.settle!(final_value: BigDecimal("-159_000_000_000"))

      expect(round.return_pct).to eq(-Arena::Round::RETURN_PCT_LIMIT)
      expect(round).to be_status_settled
    end
  end

  describe ".rank_cohort!" do
    let(:ends_on) { Date.current }

    def settled(return_pct, **attributes)
      create(:arena_round, :settled, started_on: ends_on - 6, ends_on: ends_on, return_pct: return_pct, **attributes)
    end

    def ranks(*rounds)
      described_class.rank_cohort!(horizon: "week", ends_on: ends_on)
      rounds.map { |round| round.reload.rank }
    end

    it "ranks the cohort's settled rounds by descending return" do
      middle = settled(5)
      best = settled(12)
      worst = settled(-3)

      expect(ranks(best, middle, worst)).to eq([1, 2, 3])
    end

    it "ranks a round opened late with the others, by its gap to the benchmark over its own days" do
      best = settled(4, benchmark_return_pct: -1)
      late = settled(-1, benchmark_return_pct: -3, started_on: ends_on - 1)
      last = settled(0, benchmark_return_pct: -1)

      expect(ranks(best, late, last)).to eq([1, 2, 3])
    end

    it "ranks equal rounds by age" do
      first = settled(5)
      second = settled(5)

      expect(ranks(first, second)).to eq([1, 2])
    end

    it "leaves open rounds, other horizons and other end dates unranked" do
      others = [create(:arena_round, started_on: ends_on - 6, ends_on: ends_on),
                settled(9, horizon: "month"),
                settled(9, started_on: ends_on - 13, ends_on: ends_on - 7)]

      expect(ranks(settled(5), *others)).to eq([1, nil, nil, nil])
    end
  end

  describe "#record_trade!" do
    it "creates the trade and adjusts cash, fees, and trade count together" do
      round = create(:arena_round, cash_balance: 100_000, fees_paid: 0, trades_count: 0)
      asset = create(:stock)

      round.record_trade!(asset: asset, side: "buy", shares: 10, price: 50,
                          cash_delta: -505, fee: 5, executed_on: Date.current)

      trade = round.trades.sole
      expect(trade).to have_attributes(side: "buy", shares: 10, price: 50, cash_delta: -505, fee: 5)
      expect(round.cash_balance).to eq(99_495)
      expect(round.fees_paid).to eq(5)
      expect(round.trades_count).to eq(1)
    end

    it "credits cash on a sell" do
      round = create(:arena_round, cash_balance: 1_000, fees_paid: 2, trades_count: 1)
      asset = create(:stock)

      round.record_trade!(asset: asset, side: "sell", shares: 10, price: 50,
                          cash_delta: 495, fee: 5, executed_on: Date.current)

      expect(round.cash_balance).to eq(1_495)
      expect(round.fees_paid).to eq(7)
      expect(round.trades_count).to eq(2)
    end
  end

  context "with an agent deleted after its round was ranked" do
    it "closes the gap in that round's ranks and leaves other rounds alone", :aggregate_failures do
      ranked = Array.new(3) { |n| create(:arena_round, :settled, horizon: "week", rank: n + 1) }
      other = create(:arena_round, :settled, horizon: "month", rank: 2)

      ranked.second.agent.destroy!

      expect(ranked.values_at(0, 2).map { |round| round.reload.rank }).to eq([1, 2])
      expect(other.reload.rank).to eq(2)
    end

    it "leaves the ranks alone after an unranked round goes" do
      ranked = create(:arena_round, :settled, horizon: "week", rank: 1)

      create(:arena_round, horizon: "week").agent.destroy!

      expect(ranked.reload.rank).to eq(1)
    end
  end

  context "with an open round already present" do
    it "forbids a second open round for the same agent" do
      agent = create(:arena_agent)
      create(:arena_round, agent: agent, status: "open")

      expect { create(:arena_round, agent: agent, status: "open") }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end
  end
end
