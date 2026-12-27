# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Reading an Arena agent through MCP" do
  let(:user) { create(:user) }
  let(:token) { token_of(user) }

  def read(id) = ask("get_arena_agent", id: id)

  context "with a board under way" do
    include_context "with a board under way"

    it "gives what it holds, each at its price, and how it stands next to the S&P 500", :aggregate_failures do
      agent = read("steady")

      expect(agent).to include("id" => "steady", "agent" => "Steady", "public" => true, "round" => "week", "money" => "fake", "since" => "2026-12-21", "as_of" => "2026-12-22",
                               "value_usd" => 104_000.0, "cash_usd" => 0.0, "return_percent" => 4.0, "sp500_return_percent" => 2.0, "page" => "http://www.example.com/alpha-arena/steady")
      expect(agent["holdings"].sole).to eq("symbol" => "STDY", "name" => "STDY Inc.", "currency" => "USD", "shares" => 1000.0, "bought_on" => "2026-12-21", "bought_at" => 100.0,
                                           "price" => 104.0, "value_usd" => 104_000.0, "gain_usd" => 4000.0, "percent_of_the_money" => 100.0)
      expect(agent.keys & %w[decisions finished_rounds note]).to be_empty
    end

    it "gives the latest trades, newest first, and the finished rounds", :aggregate_failures do
      create(:arena_trade, round: steady, asset: steady_stock, executed_on: monday, shares: 1000, price: 100, fee: 12.5)
      create(:arena_trade, :sell, round: steady, asset: bold_stock, executed_on: tuesday, shares: 0.004, price: 101, fee: 0)
      create(:arena_round, :on_record, agent: steady.agent, day: monday - 7, return_pct: 3, rank: 1)
      create(:arena_round, :on_record, agent: steady.agent, day: monday - 14, started_on: monday - 11)
      agent = read("steady")

      expect(agent["latest_trades"].map { |trade| trade.values_at("on", "side", "symbol", "shares", "cost_usd") }).to eq([["2026-12-22", "sell", "BOLD", 0.004, 0.0], ["2026-12-21", "buy", "STDY", 1000.0, 12.5]])
      expect(agent["finished_rounds"]).to include("counted" => 1, "beat_sp500_in" => 1)
      whole, late = agent["finished_rounds"]["latest"]
      expect(whole).to include("from" => "2026-12-14", "return_percent" => 3.0, "sp500_return_percent" => 1.0, "rank" => 1, "ranked" => 1)
      expect([whole["note"], late["from"], late["note"]]).to eq([nil, "2026-12-10", I18n.t("arena.record.partial")])
    end

    it "is found by the id that the standings give" do
      expect(read(ask("get_arena_standings", round: "week")["standings"].last["id"])).to include("agent" => "Bold")
    end
  end

  it "gives the reasons of Claude's agents, or that one gave no answer", :aggregate_failures do
    agent = create(:arena_agent, name: "Claude Opus", strategy_key: "claude_opus")
    create(:arena_decision, agent: agent, as_of: Date.new(2026, 12, 21), rationale: "Trends hold.", picks: [{ "symbol" => "AAPL", "asset_id" => 1, "reason" => "Above its average." }])
    create(:arena_decision, :failed, agent: agent, as_of: Date.new(2026, 12, 22))
    latest, before = read(agent.slug)["decisions"]

    expect(latest).to include("on" => "2026-12-22", "note" => I18n.t("arena.agent.decisions.failed_note"))
    expect(before).to include("on" => "2026-12-21", "model" => "Claude Opus 5.5", "reasoning" => "Trends hold.", "picks" => [{ "symbol" => "AAPL", "reason" => "Above its average." }])
  end

  it "says that a new agent hasn't traded yet" do
    created = create(:arena_agent, :private_agent, user: user, name: "Mine")

    expect(read(created.slug)).to include("note" => "This agent hasn't traded yet. It starts at the next daily run.", "holdings" => [], "latest_trades" => [])
  end

  it "keeps the private agents of others to themselves, as if there were none", :aggregate_failures do
    create(:arena_agent, :private_agent, name: "Secret")

    expect(read("secret")).to eq(read("nobody").sub("nobody", "secret"))
    expect(read("secret")).to start_with("There is no Arena agent with the id \"secret\" that the user can see.")
  end
end
