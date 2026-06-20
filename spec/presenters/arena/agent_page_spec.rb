# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::AgentPage do
  describe ".build" do
    it "raises RecordNotFound for an unknown slug" do
      expect { described_class.build(slug: "ghost") }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "raises RecordNotFound for an inactive agent" do
      create(:arena_agent, slug: "inactive-one", active: false)
      expect { described_class.build(slug: "inactive-one") }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "#current_value" do
    context "with no open round" do
      it "returns nil" do
        agent = create(:arena_agent)
        page = described_class.build(slug: agent.slug)
        expect(page.current_value).to be_nil
      end
    end

    context "with no asset values in the database" do
      it "returns nil without raising" do
        agent = create(:arena_agent)
        create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
        page = described_class.build(slug: agent.slug)
        expect(page.current_value).to be_nil
      end
    end

    it "returns the USD-normalised portfolio value" do
      agent = create(:arena_agent)
      stock = create(:stock, symbol: "VLT", currency: "USD")
      create(:stock_value, asset: stock, date: Date.current, base_price: 200)
      round = create(:arena_round, agent: agent, cash_balance: 5_000, starting_cash: 100_000)
      create(:arena_position, round: round, asset: stock, shares: 10)

      page = described_class.build(slug: agent.slug)
      expect(page.current_value).to eq(7_000) # 10 * 200 + 5_000 cash
    end
  end

  describe "#positions" do
    context "with no open round" do
      it "returns an empty array" do
        agent = create(:arena_agent)
        page = described_class.build(slug: agent.slug)
        expect(page.positions).to eq([])
      end
    end

    context "with no asset values in the database" do
      it "returns an empty array without raising" do
        agent = create(:arena_agent)
        stock = create(:stock, symbol: "NOVL", currency: "USD")
        round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
        create(:arena_position, round: round, asset: stock, shares: 5)
        page = described_class.build(slug: agent.slug)
        expect(page.positions).to eq([])
      end
    end

    it "returns position rows with asset, current price, unrealized P&L, shares, and entry fee" do
      agent = create(:arena_agent)
      stock = create(:stock, symbol: "PNL", currency: "USD")
      create(:stock_value, asset: stock, date: Date.current, base_price: 120)
      round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
      position = create(:arena_position, round: round, asset: stock, shares: 10, entry_price: 100)

      rows = described_class.build(slug: agent.slug).positions

      expect(rows.size).to eq(1)
      row = rows.first
      expect(row[:asset]).to eq(stock)
      expect(row[:current_price]).to eq(120)
      expect(row[:unrealized_pnl]).to eq((120 - 100) * 10) # 200
      expect(row[:position]).to eq(position)
      expect(row[:shares]).to eq(position.shares)

      # stock: 0 commission, 5bps slippage — entry_fee = 10 * 100 * 0.0005 = 0.5
      expected_fee = Arena::FeeSchedule.entry_fee(
        shares: position.shares, close: position.entry_price,
        fees: Arena::FeeSchedule.for("stock")
      )
      expect(row[:entry_fee]).to eq(expected_fee)
    end

    context "with a frictionless agent" do
      it "sets entry_fee to zero" do
        agent = create(:arena_agent, config: { "frictionless" => true })
        stock = create(:stock, symbol: "FREE", currency: "USD")
        create(:stock_value, asset: stock, date: Date.current, base_price: 50)
        round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
        create(:arena_position, round: round, asset: stock, shares: 5, entry_price: 50)

        row = described_class.build(slug: agent.slug).positions.first
        expect(row[:entry_fee]).to eq(0)
      end
    end

    context "with no price data for the asset" do
      it "sets unrealized_pnl to nil" do
        agent = create(:arena_agent)
        # Another asset gives @latest a non-nil date, but NOPX has no values.
        other = create(:stock, symbol: "ANCHOR", currency: "USD")
        create(:stock_value, asset: other, date: Date.current, base_price: 10)
        stock = create(:stock, symbol: "NOPX", currency: "USD")
        round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
        create(:arena_position, round: round, asset: stock, shares: 5, entry_price: 50)

        rows = described_class.build(slug: agent.slug).positions
        expect(rows.first[:unrealized_pnl]).to be_nil
      end
    end
  end

  describe "#transactions" do
    context "with no open round" do
      it "returns an empty array" do
        agent = create(:arena_agent)
        page = described_class.build(slug: agent.slug)
        expect(page.transactions).to eq([])
      end
    end

    it "returns the round's trades newest first" do
      agent = create(:arena_agent)
      round = create(:arena_round, agent: agent)
      older = create(:arena_trade, round: round, executed_on: Date.current - 2)
      newer = create(:arena_trade, round: round, executed_on: Date.current)

      expect(described_class.build(slug: agent.slug).transactions).to eq([newer, older])
    end
  end
end
