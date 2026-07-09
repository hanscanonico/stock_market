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

  context "with an open round already present" do
    it "forbids a second open round for the same agent" do
      agent = create(:arena_agent)
      create(:arena_round, agent: agent, status: "open")

      expect { create(:arena_round, agent: agent, status: "open") }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end
  end
end
