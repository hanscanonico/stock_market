# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Reading an Arena agent through MCP" do
  let(:user) { create(:user) }
  let(:token) { token_of(user) }

  def read(id) = ask("get_arena_agent", id: id)

  context "with a board under way" do
    include_context "with a board under way"
    include_context "with live quotes"

    it "gives what it holds, each at its price, and how it stands next to the S&P 500", :aggregate_failures do
      agent = read("steady")

      expect(agent).to include("id" => "steady", "agent" => "Steady", "public" => true, "round" => "week", "money" => "fake", "since" => "2026-12-21", "as_of" => "2026-12-22",
                               "value_usd" => 104_000.0, "cash_usd" => 0.0, "return_percent" => 4.0, "sp500_return_percent" => 2.0, "page" => "http://www.example.com/alpha-arena/steady")
      expect(agent["holdings"].sole).to eq("symbol" => "STDY", "name" => "STDY Inc.", "currency" => "USD", "shares" => 1000.0, "bought_on" => "2026-12-21", "bought_at" => 100.0,
                                           "price" => 104.0, "price_as_of" => "2026-12-22", "value_usd" => 104_000.0, "gain_usd" => 4000.0, "percent_of_the_money" => 100.0)
      expect(agent.keys & %w[decisions finished_rounds note]).to be_empty
    end

    it "dates each price, as one can be live and the next a last close", :aggregate_failures do
      steady.update!(cash_balance: 2000, fees_paid: 37.5)
      create(:arena_position, round: steady, asset: priced(:stock, "UNKN", 50, 50), shares: 1000, entry_price: 50, entry_date: monday)
      publish(live_quote("STDY", price: 148.0), live_quote("SPY", price: 505.0), asked: %w[STDY SPY UNKN])
      agent = read("steady")

      expect(agent).to include("as_of" => "2026-12-23T12:00:00-05:00", "value_usd" => 200_000.0, "cash_usd" => 2000.0, "costs_paid_usd" => 37.5)
      expect(agent["holdings"].map { |held| held.values_at("symbol", "price", "price_as_of", "percent_of_the_money") })
        .to contain_exactly(["STDY", 148.0, "2026-12-23T12:00:00-05:00", 74.0], ["UNKN", 50.0, "2026-12-22", 25.0])
    end

    it "says that somebody else's public agent is paused, and nothing of their plan", :aggregate_failures do
      steady.agent.update_columns(user_id: create(:user).id, paused_at: Time.utc(2026, 12, 21, 14))
      agent = read("steady")

      expect(agent).to include("paused_since" => "2026-12-21", "value_usd" => 104_000.0)
      expect(agent).not_to have_key("paused_because")
    end

    it "says why a holding without a price of its own is still worth something", :aggregate_failures do
      steady_stock.asset_values.delete_all
      steady_stock.update!(current_price: nil, current_price_date: nil)
      held = read("steady")["holdings"].sole

      expect(held).to include("value_usd" => 100_000.0, "price_note" => I18n.t("arena.agent.valued_at_entry_price"))
      expect(held.keys & %w[price price_as_of gain_usd]).to be_empty
    end

    it "rounds a loss of a fraction of a cent to zero, not to minus zero" do
      steady.positions.sole.update!(entry_price: 104.000001, entry_usd_price: 104.000001)

      expect(read("steady")["holdings"].sole["gain_usd"].to_s).to eq("0.0")
    end

    it "gives the latest trades, newest first, and the finished rounds", :aggregate_failures do
      create(:arena_trade, round: steady, asset: steady_stock, executed_on: monday, shares: 1000, price: 100, fee: 12.5)
      create(:arena_trade, :sell, round: steady, asset: bold_stock, executed_on: tuesday, shares: 0.004, price: 101, fee: 0)
      create(:arena_round, :on_record, agent: steady.agent, day: monday - 7, return_pct: 3, rank: 1)
      create(:arena_round, :on_record, agent: steady.agent, day: monday - 14, started_on: monday - 11)
      agent = read("steady")

      expect(agent["latest_trades"]).to eq([{ "on" => "2026-12-22", "side" => "sell", "symbol" => "BOLD", "shares" => 0.004, "price" => 101.0, "currency" => "USD", "fee_usd" => 0.0 },
                                            { "on" => "2026-12-21", "side" => "buy", "symbol" => "STDY", "shares" => 1000.0, "price" => 100.0, "currency" => "USD", "fee_usd" => 12.5 }])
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

  it "keeps to the last three decisions" do
    agent = create(:arena_agent, name: "Claude Opus", strategy_key: "claude_opus")
    (17..21).each { |day| create(:arena_decision, agent: agent, as_of: Date.new(2026, 12, day)) }

    expect(read(agent.slug)["decisions"].pluck("on")).to eq(%w[2026-12-21 2026-12-20 2026-12-19])
  end

  it "says that a new agent hasn't traded yet" do
    created = create(:arena_agent, :private_agent, user: user, name: "Mine")

    expect(read(created.slug)).to include("note" => "This agent hasn't traded yet. It starts at the next daily run.", "holdings" => [], "latest_trades" => [])
  end

  it "keeps the private agents of others and the stopped ones to themselves, as if there were none", :aggregate_failures do
    create(:arena_agent, :private_agent, name: "Secret")
    create(:arena_agent, :private_agent, user: user, name: "Stopped", active: false)

    expect(%w[secret stopped].map { |id| read(id) }).to eq(%w[secret stopped].map { |id| read("nobody").sub("nobody", id) })
    expect(read("secret")).to start_with("There is no Arena agent with the id \"secret\" that the user can see.")
  end
end
