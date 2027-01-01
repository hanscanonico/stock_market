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

  describe "#daily_costs" do
    it "tells what picking again every day cost the Random Monkey in its round", :aggregate_failures do
      monkey = create(:arena_agent, strategy_key: "random_monkey")
      create(:arena_round, agent: monkey, started_on: Date.new(2026, 12, 1), fees_paid: 3_512.5)
      other = create(:arena_agent, strategy_key: "momentum_5d")
      create(:arena_round, agent: other, fees_paid: 900)

      expect(described_class.new(agent: monkey).daily_costs)
        .to have_attributes(fees: 3_512.5, since: Date.new(2026, 12, 1), share_pct: BigDecimal("3.5125"))
      expect(described_class.new(agent: other).daily_costs).to be_nil
      expect(described_class.new(agent: create(:arena_agent, strategy_key: "random_monkey")).daily_costs).to be_nil
    end
  end

  describe "#title" do
    it "tells apart the same agent on two horizons" do
      agent = create(:arena_agent, name: "Claude Opus", horizon: "two_weeks")

      expect(described_class.build(slug: agent.slug).title).to eq("Claude Opus (2 weeks)")
    end

    it "is the name alone for a private agent, which has no horizon" do
      agent = create(:arena_agent, :private_agent, name: "My agent")

      expect(described_class.build(slug: agent.slug, viewer: agent.user).title).to eq("My agent")
    end
  end

  describe "#chart_data" do
    it "draws the S&P 500 over the closes that the agent's runs traded at, days without a turn included", :aggregate_failures do
      thursday = Date.new(2026, 11, 19)
      round = create(:arena_round, started_on: thursday + 1)
      spy = create(:etf, symbol: "SPY")
      { 0 => 100, 1 => 200, 4 => 110 }.each { |day, close| create(:stock_value, asset: spy, date: thursday + day, base_price: close) }
      [1, 4].each { |day| create(:arena_snapshot, round: round, date: thursday + day, total_value: 100_000) }

      agent, index = described_class.build(slug: round.agent.slug).chart_data[:datasets]

      expect(index[:data].values_at(0, -1)).to eq([100_000, 110_000])
      expect(agent[:data]).to eq([100_000, nil, nil, 100_000])
    end
  end

  describe "#chart_data over an outage of the Arena" do
    def line(days)
      round = create(:arena_round, started_on: Date.new(2026, 7, 9))
      days.each { |day| create(:arena_snapshot, round: round, date: round.started_on + day, total_value: 100_000) }
      described_class.build(slug: round.agent.slug).chart_data[:datasets].first
    end

    it "says between which places the agent has no value" do
      expect(line([0, 1, 12, 13])).to include(outage: [2, 11])
    end

    it "says nothing of a weekend" do
      expect(line([0, 1, 4, 5])).not_to include(:outage)
    end
  end

  describe "#cohort_sizes" do
    it "counts the settled rounds of the agent's horizon that ended with each of its own" do
      sunday = Date.current.beginning_of_week - 1
      agent = create(:arena_agent, horizon: "week")
      create(:arena_round, :settled, agent: agent, ends_on: sunday)
      create(:arena_round, :settled, agent: agent, ends_on: sunday - 7)
      create(:arena_round, :settled, horizon: "week", ends_on: sunday)
      create(:arena_round, :settled, horizon: "month", ends_on: sunday)
      create(:arena_round, horizon: "week", ends_on: sunday)

      expect(described_class.build(slug: agent.slug).cohort_sizes).to eq(sunday => 2, sunday - 7 => 1)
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

    it "stays at the last turn's, in USD, while the closes of the next one arrive", :aggregate_failures do
      agent = create(:arena_agent)
      stock = create(:stock, symbol: "VLT", currency: "USD")
      create(:stock_value, asset: stock, date: Date.yesterday, base_price: 200)
      round = create(:arena_round, agent: agent, cash_balance: 5_000, starting_cash: 100_000)
      create(:arena_position, round: round, asset: stock, shares: 10)
      value_round(round)

      create(:stock_value, asset: stock, date: Date.current, base_price: 300)

      page = described_class.build(slug: agent.slug)
      expect(page).to have_attributes(current_value: 7_000, valued_on: Date.yesterday) # 10 * 200 + 5_000 cash
      expect(page.positions.sole[:current_price]).to eq(200)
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
      position = create(:arena_position, round: round, asset: stock, shares: 10, entry_price: 100,
                                         entry_usd_price: 100)
      create(:arena_trade, round: round, asset: stock, shares: 10, price: 100, fee: 0.5, cash_delta: -1000.5)
      value_round(round)

      rows = described_class.build(slug: agent.slug).positions

      expect(rows.size).to eq(1)
      row = rows.first
      expect(row[:asset]).to eq(stock)
      expect(row[:current_price]).to eq(120)
      expect(row[:unrealized_pnl]).to eq(200)
      expect(row[:position]).to eq(position)
      expect(row[:shares]).to eq(position.shares)
      expect(row[:entry_fee]).to eq(0.5)
    end

    context "with a EUR position" do
      it "reports the buy trade's USD fee and a USD P&L at the current EUR rate" do
        agent = create(:arena_agent)
        stock = create(:stock, symbol: "AIR.PA", currency: "EUR")
        create(:stock_value, asset: stock, date: Date.current, base_price: 120)
        pair = create(:asset, symbol: "EURUSD=X", currency: "USD",
                              assetable: build(:assets_foreign_exchange, base_currency: "EUR", quote_currency: "USD"))
        create(:stock_value, asset: pair, date: Date.current, open: 1.2, high: 1.2, low: 1.2, close: 1.2)
        round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
        create(:arena_position, round: round, asset: stock, shares: 10, entry_price: 100, entry_usd_price: 110)
        create(:arena_trade, round: round, asset: stock, shares: 10, price: 100, fee: 0.55, cash_delta: -1100.55)
        value_round(round)

        row = described_class.build(slug: agent.slug).positions.first

        expect(row[:current_price]).to eq(120)
        expect(row[:entry_fee]).to eq(0.55)
        expect(row[:unrealized_pnl]).to eq(340) # 10 × 120 EUR × 1.2 − 10 × 110 USD
      end
    end

    context "with a CNY-quoted FX position" do
      it "values the position in USD, so a flat USD price yields a P&L near zero" do
        agent = create(:arena_agent)
        pair = create(:asset, symbol: "USDCNY=X", currency: "CNY", current_price: 7,
                              assetable: build(:assets_foreign_exchange, base_currency: "USD", quote_currency: "CNY"))
        create(:stock_value, asset: pair, date: Date.current, base_price: 7)
        round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
        create(:arena_position, round: round, asset: pair, shares: 19_980.02, entry_price: 6.8, entry_usd_price: 1)
        create(:arena_trade, round: round, asset: pair, shares: 19_980.02, price: 6.8, fee: 19.98,
                             cash_delta: -20_000)
        value_round(round)

        row = described_class.build(slug: agent.slug).positions.first

        expect(row[:entry_fee]).to eq(19.98)
        expect(row[:unrealized_pnl]).to be_within(0.01).of(0)
      end
    end

    context "with no FX rate for the position's currency" do
      it "leaves the P&L unknown and says the position is valued at the price paid" do
        agent = create(:arena_agent)
        stock = create(:stock, symbol: "EXOT", currency: "XYZ")
        create(:stock_value, asset: stock, date: Date.current, base_price: 50)
        round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
        create(:arena_position, round: round, asset: stock, shares: 5, entry_price: 50, entry_usd_price: 10)
        value_round(round)

        row = described_class.build(slug: agent.slug).positions.first

        expect(row).to include(current_price: 50, unrealized_pnl: nil, price_note: "Valued at the purchase price")
      end
    end

    context "with a held asset that stopped quoting" do
      it "shows its last close and the date it was last quoted" do
        agent = create(:arena_agent)
        anchor = create(:stock, symbol: "ANCHOR", currency: "USD")
        create(:stock_value, asset: anchor, date: Date.new(2026, 11, 30), base_price: 10)
        gone = create(:stock, symbol: "GONE", currency: "USD")
        create(:stock_value, asset: gone, date: Date.new(2026, 11, 2), base_price: 60)
        round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
        create(:arena_position, round: round, asset: gone, shares: 5, entry_price: 50, entry_usd_price: 50)
        value_round(round)

        row = described_class.build(slug: agent.slug).positions.first

        expect(row).to include(current_price: 60, unrealized_pnl: 50, price_note: "Priced as of November 2, 2026")
      end
    end

    context "with a trusted price" do
      it "has no price note" do
        agent = create(:arena_agent)
        stock = create(:stock, symbol: "FRESH", currency: "USD")
        create(:stock_value, asset: stock, date: Date.current, base_price: 50)
        round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
        create(:arena_position, round: round, asset: stock, shares: 5, entry_price: 50)
        value_round(round)

        expect(described_class.build(slug: agent.slug).positions.first[:price_note]).to be_nil
      end
    end

    context "with no buy trade for the position" do
      it "leaves the entry fee unknown rather than estimating it" do
        agent = create(:arena_agent)
        stock = create(:stock, symbol: "ORPH", currency: "USD")
        create(:stock_value, asset: stock, date: Date.current, base_price: 50)
        round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
        create(:arena_position, round: round, asset: stock, shares: 5, entry_price: 50, entry_usd_price: 50)
        value_round(round)

        row = described_class.build(slug: agent.slug).positions.first
        expect(row[:entry_fee]).to be_nil
      end
    end

    context "with no price data for the asset" do
      it "sets unrealized_pnl to nil" do
        agent = create(:arena_agent)
        other = create(:stock, symbol: "ANCHOR", currency: "USD")
        create(:stock_value, asset: other, date: Date.current, base_price: 10)
        stock = create(:stock, symbol: "NOPX", currency: "USD")
        round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
        create(:arena_position, round: round, asset: stock, shares: 5, entry_price: 50)
        value_round(round)

        row = described_class.build(slug: agent.slug).positions.first
        expect(row).to include(current_price: nil, unrealized_pnl: nil, price_note: "Valued at the purchase price")
      end
    end
  end

  describe "#trades_after" do
    it "leaves out what Claude's agent sold between two decisions, such as a company bought out" do
      round = create(:arena_round, agent: create(:arena_agent, strategy_key: "claude_opus"), started_on: Date.current - 2)
      older, newer = [2, 0].map { |ago| create(:arena_decision, agent: round.agent, as_of: Date.current - ago) }
      bought = create(:arena_trade, round: round, side: "buy", executed_on: Date.current - 2)
      create(:arena_trade, round: round, side: "sell", executed_on: Date.current - 1)

      page = described_class.build(slug: round.agent.slug)
      expect([older, newer].map { |decision| page.trades_after(decision) }).to eq([{ "buy" => [bought] }, {}])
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
