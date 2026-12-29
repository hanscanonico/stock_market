# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::MyAgentsPage do
  let(:user) { create(:user, :pro) }

  describe "#agents" do
    it "returns the user's agents newest first" do
      older = create(:arena_agent, :owned, user: user, created_at: 2.days.ago)
      newer = create(:arena_agent, :owned, user: user, created_at: 1.hour.ago)
      create(:arena_agent) # someone else's

      expect(described_class.build(user: user).agents).to eq([newer, older])
    end
  end

  describe "#upgrade?" do
    it "is for a free member with every free agent in use", :aggregate_failures do
      free_member = create(:user)
      expect(described_class.build(user: free_member)).not_to be_upgrade
      create(:arena_agent, :private_agent, user: free_member)
      expect(described_class.build(user: free_member)).to be_upgrade
    end
  end

  describe "#rows" do
    context "with no current round" do
      it "reports nil value and return" do
        agent = create(:arena_agent, :owned, user: user)

        row = described_class.build(user: user).rows.first

        expect(row[:agent]).to eq(agent)
        expect(row[:current_value]).to be_nil
        expect(row[:current_return]).to be_nil
      end
    end

    it "names the well-known strategy that a member wrote again" do
      %w[VTI BND].each { |symbol| create(:etf, symbol: symbol, asset_values_count: 2) }
      { "custom_rules" => Arena::RuleTemplate.find("golden_cross"), "fixed_mix" => Arena::Classic.find("sixty_forty") }
        .each { |key, known| create(:arena_agent, :owned, user: user, strategy_key: key, config: known.config) }

      expect(described_class.build(user: user).rows.pluck(:label)).to contain_exactly("Golden cross", "60/40 portfolio")
    end

    context "with an open round holding a position" do
      it "gives its value and return after its last turn" do
        agent = create(:arena_agent, :owned, user: user, strategy_key: "momentum_5d")
        stock = create(:stock, symbol: "MYA", currency: "USD")
        create(:stock_value, asset: stock, date: Date.yesterday, base_price: 200)
        round = create(:arena_round, agent: agent, cash_balance: 5_000, starting_cash: 100_000)
        create(:arena_position, round: round, asset: stock, shares: 10)
        value_round(round)
        create(:stock_value, asset: stock, date: Date.current, base_price: 300)

        row = described_class.build(user: user).rows.first

        expect(row[:label]).to eq("Momentum Rider")
        expect(row[:current_value]).to eq(7_000) # 10 * 200 + 5_000
        expect(row[:current_return]).to eq(-93.0) # (7_000 - 100_000) / 100_000 * 100
      end
    end
  end
end
