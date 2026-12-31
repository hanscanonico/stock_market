# frozen_string_literal: true

# A house Claude agent's settled monthly round: Fortinet bought for $20,000 and sold for $29,514, Generac bought for
# $15,000 and held at the end, worth $12,815 then.
RSpec.shared_context "with a Claude monthly round" do
  let(:ends_on) { Date.new(2026, 12, 31) }
  let(:agent) do
    create(:arena_agent, name: "Claude Opus", slug: "claude-opus", strategy_key: "claude_opus", horizon: "month",
                         config: { "top_n" => 2 })
  end
  let(:fortinet) { create(:stock, symbol: "FTNT", name: "Fortinet, Inc.") }
  let(:generac) { create(:stock, symbol: "GNRC", name: "Generac Holdings Inc.") }
  let(:round) do
    create(:arena_round, :settled, agent: agent, horizon: "month", started_on: Date.new(2026, 12, 1), ends_on: ends_on,
                                   rank: 1, final_value: 107_329, return_pct: 7.329, benchmark_return_pct: -0.58,
                                   fees_paid: 65, cash_balance: 94_514)
  end
  let(:purchases) { Arena::RoundPurchases.of([round]).fetch(round) }

  before do
    create(:arena_trade, round: round, asset: fortinet, side: "buy", cash_delta: -20_000, fee: 20,
                         executed_on: Date.new(2026, 12, 3))
    create(:arena_trade, round: round, asset: fortinet, side: "sell", cash_delta: 29_514, fee: 30,
                         executed_on: Date.new(2026, 12, 21))
    create(:arena_trade, round: round, asset: generac, side: "buy", cash_delta: -15_000, fee: 15,
                         executed_on: Date.new(2026, 12, 8))
    create(:arena_position, round: round, asset: generac, settled_usd_value: 12_815)
    create(:arena_snapshot, round: round, date: Date.new(2027, 1, 4))
    create(:arena_decision, agent: agent, as_of: Date.new(2026, 12, 3), model: "claude-opus-5-6",
                            picks: [{ "symbol" => "FTNT", "asset_id" => fortinet.id, "reason" => "Firewall demand." },
                                    { "symbol" => "GNRC", "asset_id" => generac.id, "reason" => "Storm season." }])
  end
end
