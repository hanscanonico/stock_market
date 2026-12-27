# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::SetPicksService do
  let(:apple) { create(:stock, symbol: "AAPL") }
  let(:gold) { create(:etf, symbol: "GLD") }
  let(:nova) { create(:arena_agent, :private_agent, strategy_key: "assistant_picks", config: { "top_n" => 1 }) }

  def send_list(*assets, agent: nova)
    described_class.call(agent: agent, picks: assets.index_with { " " }, sent_by: "Claude", summary: "")
  end

  before { [apple, gold].each { |asset| seed_asset_values(asset, [Date.current - 2, Date.current - 1]) { { close: 100 } } } }

  it "keeps the picks for the closes of the next day, without the reasons that are blank" do
    expect(send_list(apple)).to have_attributes(persisted?: true, as_of: Date.tomorrow, model: "Claude", rationale: nil,
                                                picks: [{ "symbol" => "AAPL", "asset_id" => apple.id }])
  end

  it "leaves the list of the day as it was once a later one is refused", :aggregate_failures do
    send_list(apple)

    expect(send_list(apple, gold).errors).to be_of_kind(:base, :more_picks_than_places)
    expect(nova.decisions.sole.pick_asset_ids).to eq([apple.id])
  end

  it "refuses to decide for an agent that decides for itself, whose own decision of the day it would replace", :aggregate_failures do
    claude = create(:arena_agent, strategy_key: "claude_opus")

    expect(send_list(apple, agent: claude).errors).to be_of_kind(:base, :takes_no_picks)
    expect(Arena::Decision.count).to eq(0)
  end

  it "refuses what the Arena can't trade: no recent price, or a company bought out for cash", :aggregate_failures do
    stopped = create(:stock, symbol: "OLD").tap { |asset| seed_asset_values(asset, [Date.current - 41, Date.current - 40]) { { close: 100 } } }
    stub_const("AssetTakeover::REGISTRY",
               { "AAPL" => AssetTakeover.new(symbol: "AAPL", closed_on: Date.yesterday, cash_per_share: 10.to_d) })

    expect([stopped, apple].map { |asset| send_list(asset).errors.full_messages.sole }).to match([include("OLD"), include("AAPL")])
    expect(send_list(gold).errors).to be_empty
  end
end
