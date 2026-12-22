# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::OpenAgentRoundJob do
  def stock_with_history(symbol, closes, start_date)
    asset = create(:stock, symbol: symbol)
    closes.each_with_index do |close, i|
      create(:stock_value, asset: asset, date: start_date + i.days, base_price: close)
    end
    asset
  end

  let(:agent) { create(:arena_agent, :private_agent, strategy_key: "momentum_5d", config: { "top_n" => 2 }) }

  context "with market data" do
    before { 3.times { |n| stock_with_history("M#{n}", [100, 100, 100, 100, 100, 101 + n], Date.current - 6) } }

    it "opens and allocates the agent's first round" do
      described_class.perform_now(agent)

      round = agent.reload.current_round
      expect(round).to be_present
      expect(round.started_on).to eq(Date.yesterday)
      expect(round.positions.status_open.count).to eq(2)
    end

    context "with an already-open round" do
      it "does not open a second round" do
        described_class.perform_now(agent)
        expect { described_class.perform_now(agent) }.not_to(change { agent.rounds.count })
      end
    end
  end

  context "with crypto priced over a weekend its stocks were closed" do
    let(:friday) { Date.new(2026, 12, 18) }
    let(:above) do
      { "indicator_kind" => "price", "comparator" => "is_above", "compare_kind" => "sma", "compare_period" => 20,
        "compare_output" => "value" }
    end
    let(:agent) do
      config = Arena::StrategyRegistry.config_for("custom_rules", { "symbols" => ["M0"], "top_n" => 1, "buy" => [above] })
      create(:arena_agent, :private_agent, strategy_key: "custom_rules", config: config)
    end

    it "buys its stock at Friday's close at once" do
      stock_with_history("M0", [*Array.new(20, 100), 110], friday - 20)
      coin = create(:crypto, symbol: "BTC-USD")
      4.times { |n| create(:stock_value, asset: coin, date: friday - 1 + n) }

      described_class.perform_now(agent)

      expect(agent.reload.current_round.started_on).to eq(friday + 2)
      expect(agent.current_round.positions.status_open.map(&:entry_price)).to eq([110])
    end
  end

  context "without market data" do
    it "does not open a round" do
      described_class.perform_now(agent)

      expect(agent.reload.current_round).to be_nil
    end
  end
end
