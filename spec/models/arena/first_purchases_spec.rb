# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::FirstPurchases do
  let(:agent) { create(:arena_agent) }
  let(:monday) { Date.new(2026, 11, 2) }

  it "gives the rounds that traded after their first day what their first purchases kept would have made",
     :aggregate_failures do
    later = round_with_first_purchases(agent, monday, real: -1.5, kept: 2)
    first_day_only = round_with_first_purchases(agent, monday + 7, real: 3, kept: 3, later: false)
    unvalued = round_with_first_purchases(agent, monday + 14, real: 1, kept: 0).tap { |round| round.update!(kept_value: nil) }

    kept = described_class.of([later, first_day_only, unvalued])

    expect(kept.keys).to eq([later])
    expect(kept.fetch(later)).to have_attributes(return_pct: 2, gap: -3.5)
  end

  context "with a round whose only later trade is a takeover's cash payment" do
    let(:bought_out) { create(:stock, symbol: "GONE") }

    before do
      stub_const("AssetTakeover::REGISTRY",
                 { "GONE" => AssetTakeover.new(symbol: "GONE", closed_on: monday + 2, cash_per_share: 50.to_d) })
    end

    it "counts the agent's own trades only" do
      round = round_with_first_purchases(agent, monday, real: 1, kept: 1, later: false)
      create(:arena_trade, round: round, asset: bought_out, side: "sell", executed_on: monday + 3)
      sold_before = round_with_first_purchases(agent, monday - 7, real: 1, kept: 2, later: false)
      create(:arena_trade, round: sold_before, asset: bought_out, side: "sell", executed_on: monday - 6)

      expect(described_class.of([round, sold_before]).keys).to eq([sold_before])
    end
  end

  it "rounds the gap as the page shows it" do
    round = round_with_first_purchases(agent, monday, real: 1.004, kept: 1)

    expect(described_class.of([round]).fetch(round).gap).to eq(0)
  end
end
