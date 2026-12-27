# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The page of an agent that takes picks from its owner's assistant" do
  let!(:nova) { create(:arena_agent, :owned, name: "Nova", slug: "nova", strategy_key: "assistant_picks", config: { "top_n" => 3 }) }
  let(:apple) { create(:stock, symbol: "AAPL") }
  let(:gold) { create(:etf, symbol: "GLD") }

  def lists = response.parsed_body.css("#decision-log article").map { |list| list.text.squish }

  def send_list(as_of, *assets, **)
    picks = assets.map { |asset| { symbol: asset.symbol, asset_id: asset.id, reason: "Reason for #{asset.symbol}" } }
    create(:arena_decision, agent: nova, as_of: as_of, picks: picks, model: "claude.ai: Claude", rationale: "The whole idea", **)
  end

  def trade(round, side, asset, on:) = create(:arena_trade, round: round, asset: asset, side: side, executed_on: on)

  it "tells its owner what to ask, and a visitor that it hasn't started", :aggregate_failures do
    get alpha_arena_agent_path("nova")
    expect(main_text).to include("This agent hasn't traded yet")

    sign_in nova.user
    get alpha_arena_agent_path("nova")
    expect(main_text).to include("Connect Claude, ChatGPT or another assistant", "Pick 3 assets for my Arena agent “Nova” and say why.")
    expect(response.parsed_body.at_css("main .arena-panel a")["href"]).to eq(ai_assistants_path)
  end

  context "with two lists" do
    let(:round) { create(:arena_round, agent: nova, started_on: Date.new(2026, 12, 14)) }

    before do
      send_list(Date.new(2026, 12, 12), apple)
      send_list(Date.new(2026, 12, 16), gold, updated_at: Time.utc(2026, 12, 15, 9))
      trade(round, "buy", apple, on: Date.new(2026, 12, 14))
      trade(round, "sell", apple, on: Date.new(2026, 12, 16))
      trade(round, "buy", gold, on: Date.new(2026, 12, 17))
    end

    it "shows what each led to until the next one, and to its owner alone what the assistant wrote", :aggregate_failures do
      sign_in nova.user
      get alpha_arena_agent_path("nova")
      expect(lists.first).to include("From Dec 16, 2026", "Sent on Dec 15, 2026 by claude.ai: Claude", "Bought GLD · Sold AAPL", "The whole idea", "GLD — Reason for GLD")
      expect(lists.last).to include("From Dec 12, 2026", "Bought AAPL")
      expect(lists.last).not_to include("Sold")

      sign_out nova.user
      get alpha_arena_agent_path("nova")
      expect(lists.first).to include("Bought GLD · Sold AAPL", "1 pick GLD")
      expect(lists.join).not_to match(/Reason|idea|claude/i)
    end

    it "keeps the trades of a newer page's list out of an older page", :aggregate_failures do
      stub_const("Arena::AgentPage::DECISIONS_PER_PAGE", 1)
      sign_in nova.user
      get alpha_arena_agent_path("nova", page: 2)

      expect(lists.sole).to include("From Dec 12, 2026", "Bought AAPL")
      expect(lists.sole).not_to include("Sold")
    end

    it "says that a list is all in cash, and hasn't traded" do
      send_list(Date.new(2026, 12, 20))
      get alpha_arena_agent_path("nova")

      expect(lists.first).to include("No trade so far", "Everything in cash")
    end
  end
end
