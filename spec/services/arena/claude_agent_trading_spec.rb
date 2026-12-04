# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Claude agent trading through the engine" do
  def stock_with_history(symbol)
    asset = create(:stock, symbol: symbol, currency: "USD")
    6.times { |i| create(:stock_value, asset: asset, date: Date.current - (5 - i).days, base_price: 100 + i) }
    asset
  end

  def picks_for(*assets)
    assets.map { |asset| { "symbol" => asset.symbol, "asset_id" => asset.id, "reason" => "thesis" } }
  end

  let(:agent) do
    create(:arena_agent, strategy_key: "claude_opus", horizon: "week", config: { "top_n" => 2 })
  end
  let!(:stocks) { Array.new(4) { |n| stock_with_history("C#{n}") } }

  context "with a succeeded decision for the day" do
    it "buys the top_n picks in the decision's order, with normal fees" do
      create(:arena_decision, agent: agent, as_of: Date.current, picks: picks_for(stocks[3], stocks[1], stocks[0]))
      round = create(:arena_round, agent: agent, started_on: Date.current, ends_on: Date.current.end_of_week)

      Arena::RebalanceService.call(round: round, on: Date.current)

      expect(round.positions.status_open.map(&:asset)).to contain_exactly(stocks[3], stocks[1])
      expect(round.trades.side_buy).to all(have_attributes(fee: a_value > 0))
    end
  end

  context "with a held book on a rebalance day" do
    let(:round) do
      create(:arena_round, agent: agent, started_on: Date.current - 1, ends_on: Date.current.end_of_week)
    end

    before do
      create(:arena_decision, agent: agent, as_of: Date.current - 1, picks: picks_for(stocks[0], stocks[1]))
      Arena::RebalanceService.call(round: round, on: Date.current - 1)
    end

    it "holds every position without a decision for the day" do
      expect { Arena::RebalanceService.call(round: round, on: Date.current) }
        .not_to(change { [round.reload.trades_count, round.positions.status_open.pluck(:asset_id).sort] })
    end

    it "holds every position after a failed decision for the day" do
      create(:arena_decision, :failed, agent: agent, as_of: Date.current)

      expect { Arena::RebalanceService.call(round: round, on: Date.current) }
        .not_to(change { [round.reload.trades_count, round.positions.status_open.pluck(:asset_id).sort] })
    end

    it "rotates into a succeeded decision's new picks" do
      create(:arena_decision, agent: agent, as_of: Date.current, picks: picks_for(stocks[2], stocks[3]))

      Arena::RebalanceService.call(round: round, on: Date.current)

      expect(round.positions.status_open.map(&:asset)).to contain_exactly(stocks[2], stocks[3])
    end
  end

  context "with a monthly agent inside its hysteresis band" do
    let(:agent) do
      create(:arena_agent, strategy_key: "claude_opus", horizon: "month", config: { "top_n" => 2 })
    end

    it "keeps a holding the decision ranks just past top_n" do
      round = create(:arena_round, agent: agent, started_on: Date.current - 1, ends_on: Date.current.end_of_month)
      create(:arena_decision, agent: agent, as_of: Date.current - 1, picks: picks_for(stocks[0], stocks[1]))
      Arena::RebalanceService.call(round: round, on: Date.current - 1)
      create(:arena_decision, agent: agent, as_of: Date.current, picks: picks_for(stocks[2], stocks[0], stocks[1]))

      Arena::RebalanceService.call(round: round, on: Date.current)

      expect(round.positions.status_open.map(&:asset)).to contain_exactly(stocks[0], stocks[1])
    end
  end

  context "with a day-horizon round opened without a decision" do
    let(:agent) { create(:arena_agent, strategy_key: "claude_haiku", horizon: "week", config: { "top_n" => 2 }) }

    it "stays in cash for the day" do
      round = Arena::RoundOpeningService.call(agent: agent, on: Date.current)

      expect(round.positions).to be_empty
      expect(round.cash_balance).to eq(round.starting_cash)
    end
  end
end
