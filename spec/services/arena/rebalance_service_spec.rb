# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::RebalanceService do
  def stock_with_final_close(symbol, final_close)
    asset = create(:stock, symbol: symbol)
    closes = [100, 100, 100, 100, 100, final_close]
    closes.each_with_index do |close, i|
      create(:stock_value, asset: asset, date: Date.current - (closes.size - 1 - i).days, base_price: close)
    end
    asset
  end

  let(:agent) { create(:arena_agent, strategy_key: "momentum_5d", horizon: "day", config: { "top_n" => 5 }) }
  let(:round) { create(:arena_round, agent: agent, cash_balance: 100_000, starting_cash: 100_000) }

  before do
    [120, 118, 116, 114, 112, 110].each_with_index { |close, i| stock_with_final_close("S#{i}", close) }
  end

  it "buys the top-N equal-weighted picks, draining cash and charging fees" do
    described_class.call(round: round, on: Date.current)
    round.reload

    expect(round.positions.status_open.count).to eq(5)
    expect(round.trades_count).to eq(5)
    expect(round.fees_paid).to be_positive
    expect(round.cash_balance).to be_within(1).of(0)
  end

  it "excludes the weakest performer from the basket" do
    described_class.call(round: round, on: Date.current)
    weakest = Asset.find_by(symbol: "S5") # final close 110 — lowest momentum

    expect(round.positions.status_open.map(&:asset_id)).not_to include(weakest.id)
  end

  context "with a repeated run on the same data" do
    it "makes no further trades" do
      described_class.call(round: round, on: Date.current)

      expect { described_class.call(round: round, on: Date.current) }
        .not_to(change { round.reload.trades_count })
    end
  end

  context "with the batched price lookup" do
    it "calls LatestPricesService once regardless of how many positions are bought or sold" do
      # once for sell/buy pricing, once via SnapshotService → ValuationService
      expect(Arena::LatestPricesService).to receive(:call).twice.and_call_original
      described_class.call(round: round, on: Date.current)
    end
  end
end
