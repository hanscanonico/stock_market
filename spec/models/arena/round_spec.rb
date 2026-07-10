# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Round do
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
    it "ranks the cohort's settled rounds by descending return" do
      started_on = Date.current
      middle = create(:arena_round, :settled, started_on: started_on, return_pct: 5)
      best = create(:arena_round, :settled, started_on: started_on, return_pct: 12)
      worst = create(:arena_round, :settled, started_on: started_on, return_pct: -3)

      described_class.rank_cohort!(horizon: best.horizon, started_on: started_on)

      expect([best, middle, worst].map { |round| round.reload.rank }).to eq([1, 2, 3])
    end

    it "leaves open rounds and other cohorts unranked" do
      started_on = Date.current
      settled = create(:arena_round, :settled, started_on: started_on, return_pct: 5)
      open_round = create(:arena_round, started_on: started_on)
      other_cohort = create(:arena_round, :settled, started_on: started_on - 7, return_pct: 9)

      described_class.rank_cohort!(horizon: settled.horizon, started_on: started_on)

      expect(settled.reload.rank).to eq(1)
      expect(open_round.reload.rank).to be_nil
      expect(other_cohort.reload.rank).to be_nil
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

  context "with an open round already present" do
    it "forbids a second open round for the same agent" do
      agent = create(:arena_agent)
      create(:arena_round, agent: agent, status: "open")

      expect { create(:arena_round, agent: agent, status: "open") }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end
  end
end
