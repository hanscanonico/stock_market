# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The Alpha Arena through MCP" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:token) { token_of(user) }

  describe "the standings" do
    include_context "with a board under way"

    it "rank the public agents next to the S&P 500, on a date", :aggregate_failures do
      create(:arena_agent, :private_agent, name: "Hidden")
      board = ask("get_arena_standings", round: "week")

      expect(board).to include("round" => "week", "money" => "fake", "as_of" => "2026-12-22", "sp500" => { "since" => "2026-12-21", "return_percent" => 2.0 })
      expect(board["standings"].pluck("rank", "agent", "return_percent", "ahead_of_sp500_points")).to eq([[1, "Steady", 4.0, 2.0], [2, "Bold", 1.0, -1.0]])
      expect(board["standings"].first["page"]).to eq("http://www.example.com/alpha-arena/steady")
    end

    it "set each round under way against its monkeys, in the words of the site", :aggregate_failures do
      steady.update!(monkeys_beaten: 973)
      board = ask("get_arena_standings", round: "week")

      expect(board["standings"].to_h { |row| [row["agent"], row["against_monkeys"]] })
        .to eq("Steady" => "Ahead of 97% of 1,000 monkeys", "Bold" => nil)
      expect(board["monkeys"]).to include("1,000 monkeys", "With 2 agents", "10%")
    end

    it "give the user's own agents, private ones too, and nobody else's", :aggregate_failures do
      create(:arena_agent, :private_agent, name: "Hidden")
      create(:arena_agent, :private_agent, user: user, name: "Mine")

      expect(ask("list_arena_agents")).to include("total" => 1, "running" => 1, "limit" => 1)
      expect(ask("list_arena_agents")["agents"].sole).to include("agent" => "Mine", "strategy" => "Momentum Rider", "public" => false)
    end
  end

  it "names the well-known strategy that an agent's rules are" do
    create(:arena_agent, :private_agent, user: user, strategy_key: "custom_rules", config: Arena::RuleTemplate.find("golden_cross").config)

    expect(ask("list_arena_agents")["agents"].sole).to include("strategy" => "Golden cross")
  end

  context "with three stocks to trade" do
    let(:oversold) do
      { strategy: "custom_rules", settings: { symbols: %w[s0 S1], buy: [{ indicator: "rsi", comparator: "is_below", threshold: 30 }],
                                              sell: [{ indicator: "price", comparator: "is_above", compare_indicator: "sma", compare_period: 20 }], stop_loss: 10 } }
    end
    let(:momentum) { { strategy: "momentum_5d", settings: { top_n: 2, lookback: 5 }, rounds: "week", from: "2025-03-03", to: "2025-03-28" } }

    before do
      travel_to Time.utc(2025, 3, 31, 12)
      dates = (Date.new(2025, 1, 6)..Date.new(2025, 3, 28)).select(&:on_weekday?)
      3.times { |n| seed_asset_values(create(:stock, symbol: "S#{n}"), dates) { |_, index| { close: 100 + (index * (n + 1)) } } }
    end

    it "creates a private agent with the user's own rules, which the site then shows", :aggregate_failures do
      created = ask("create_arena_agent", name: "Dip buyer", **oversold)

      expect(created).to include("arena_agent" => "created", "agent" => "Dip buyer", "public" => false, "money" => "fake",
                                 "page" => "http://www.example.com/alpha-arena/dip-buyer")
      expect(created["does"].join(" ")).to include("S0 and S1", "its 14-day RSI is below 30", "the price is above its 20-day average", "10")
      sign_in user
      get arena_agents_path
      expect(main_text).to include("Dip buyer")
    end

    it "creates rules that read another instrument, which it then gives back and the site words", :aggregate_failures do
      create(:asset, symbol: "^VIX", name: "CBOE Volatility Index", currency: "USD", assetable: build(:assets_index), asset_values_count: 2)
        .then { |vix| seed_asset_values(vix, [Date.new(2025, 3, 27), Date.new(2025, 3, 28)]) { |_, index| { close: 15 + index } } }
      settings = { symbols: ["S0"], buy: [{ indicator: "price", comparator: "is_above", threshold: 30, watch: "^vix" }],
                   sell: [{ indicator: "price", comparator: "is_below", threshold: 20, watch: "^VIX" }] }

      created = ask("create_arena_agent", name: "Fear", strategy: "custom_rules", settings: settings)
      expect(created["does"]).to include("Buys when the VIX is above 30", "Sells when the VIX is below 20")
      expect(ask("get_arena_agent", id: created["id"])["settings"]["buy"]).to eq([{ "indicator" => "price", "comparator" => "is_above", "threshold" => 30, "watch" => "^VIX" }])
      expect(refusal_of("run_backtest", strategy: "custom_rules", settings: settings.merge(buy: [{ indicator: "price", comparator: "crosses_above", threshold: 30, watch: "^VIX" }])))
        .to include("“is above” or “is below” on another instrument")
    end

    it "refuses a second agent on the free plan, naming the limit, and creates nothing", :aggregate_failures do
      create(:arena_agent, :private_agent, user: user)

      expect(refusal_of("create_arena_agent", name: "Second", **oversold))
        .to eq("No agent was created: the free plan has 1 Arena agent, and there is no room left. Delete one at http://www.example.com/alpha-arena/agents. " \
               "Pro has no limit: http://www.example.com/pricing")
      expect(user.arena_agents.count).to eq(1)
    end

    it "ranks an agent in public on Pro alone", :aggregate_failures do
      expect(refusal_of("create_arena_agent", name: "Star", strategy: "momentum_5d", public_round: "month")).to include("takes Pro (http://www.example.com/pricing)")

      user.update!(plan: "pro")
      expect(ask("create_arena_agent", name: "Star", strategy: "momentum_5d", public_round: "month")).to include("public" => true, "round" => "month")
    end

    it "says what is wrong with the rules", :aggregate_failures do
      expect(refusal_of("create_arena_agent", name: "Empty", strategy: "custom_rules")).to start_with("No agent was created: ")
      expect(ask("run_backtest", strategy: "custom_rules", settings: { symbols: ["NOPE"] })).to include('no asset with the symbol "NOPE"')
      expect(refusal_of("run_backtest", strategy: "momentum_5d", settings: { top_n: 2 }, from: "1990-01-01")).to start_with("No backtest was started: ")
    end

    it "runs a backtest, whose result the assistant and the site then show", :aggregate_failures do
      expect(ask("run_backtest", **momentum)).to include("backtest" => "started", "status" => "queued", "from" => "2025-03-03", "to" => "2025-03-28", "rounds" => "week")
      perform_enqueued_jobs(only: Arena::BacktestJob)

      done = ask("get_backtest", id: ask("list_backtests")["backtests"].sole["id"])
      expect(done).to include("status" => "succeeded", "strategy" => "Momentum Rider", "settings" => { "top_n" => 2, "lookback" => 5 })
      expect(done["result"]).to include("started_with_usd" => 100_000.0, "return_percent" => a_value > 0, "costs_paid_usd" => a_value > 0)
      expect(ask("run_backtest", **momentum)).to include("backtest" => "already asked for", "id" => done["id"], "result" => done["result"])

      sign_in user
      get arena_backtests_path
      expect(main_text).to include("Momentum Rider")
    end

    it "refuses settings that the strategy doesn't read, sooner than testing without them", :aggregate_failures do
      settings = { top_n: 2, stop_loss: 5, symbols: ["NOPE"] }

      expect(refusal_of("run_backtest", strategy: "momentum_5d", settings: settings)).to eq("momentum_5d doesn't use stop_loss and symbols. It takes: top_n, lookback.")
      expect(refusal_of("create_arena_agent", name: "Rider", strategy: "momentum_5d", settings: settings)).to start_with("momentum_5d doesn't use stop_loss")
      expect(Arena::Backtest.count + Arena::Agent.count).to eq(0)
    end

    it "refuses a number outside the strategy's own range, sooner than testing another one", :aggregate_failures do
      expect(refusal_of("run_backtest", strategy: "momentum_5d", settings: { lookback: 90 })).to eq("momentum_5d takes a lookback from 1 to 60, not 90.")
      expect(refusal_of("create_arena_agent", name: "Slow", strategy: "all_weather", settings: { lookback: 4 })).to include("from 5 to 90, not 4")
      expect(Arena::Backtest.count + Arena::Agent.count).to eq(0)
      expect(ask("create_arena_agent", name: "Edge", strategy: "all_weather", settings: { lookback: 90 })["settings"]).to eq("top_n" => 5, "lookback" => 90)
    end

    it "refuses more places than symbols, which would hold them in larger parts than asked", :aggregate_failures do
      expect(refusal_of("run_backtest", strategy: "custom_rules", settings: { **oversold[:settings], symbols: %w[S0 s0 S1], top_n: 3 }))
        .to eq("top_n is 3, but only 2 symbols are given: it can't be more than 2.")
      expect(refusal_of("run_backtest", strategy: "custom_rules", settings: { **oversold[:settings], symbols: %w[S0], top_n: 2 }))
        .to eq("top_n is 2, but only one symbol is given: it can't be more than 1.")
      expect(Arena::Backtest.count).to eq(0)
    end

    it "says how many versions were tried on one asset, from the start of the second", :aggregate_failures do
      seed_asset_values(create(:stock, symbol: "S9"), (Date.new(2024, 6, 3)..Date.new(2025, 3, 28)).select(&:on_weekday?)) { |_, index| { close: 100 + (index % 9) } }
      rsi = { indicator: "rsi", period: 5 }
      single = { strategy: "custom_rules", from: "2024-10-01", to: "2025-03-21",
                 settings: { symbols: %w[S9], buy: [{ **rsi, comparator: "is_below", threshold: 30 }], sell: [{ **rsi, comparator: "is_above", threshold: 70 }] } }
      expect(ask("run_backtest", **single)).not_to have_key("versions_tried")
      perform_enqueued_jobs(only: Arena::BacktestJob)

      tried = "This is one of 2 versions you tested on S9 over some or all of the same years."
      second = ask("run_backtest", **single, settings: { **single[:settings], stop_loss: 12 })
      expect(second).to include("backtest" => "started", "versions_tried" => tried)
      perform_enqueued_jobs(only: Arena::BacktestJob)

      ids = ask("list_backtests")["backtests"].pluck("id")
      expect(ask("compare_backtests", ids: ids)["backtests"].pluck("versions_tried")).to all(start_with(tried))
      expect(ask("run_backtest", **single, to: "2025-03-28")).to include("backtest" => "started", "versions_tried" => tried)
    end

    it "tells assistants where to read the versions tried" do
      tools = mcp_request("tools/list", token: token)["result"]["tools"].select { |tool| tool["name"].end_with?("_backtest", "_backtests") }

      expect(tools.select { |tool| tool["description"].include?("versions_tried") }.pluck("name")).to include("get_backtest", "compare_backtests")
    end

    it "gives the settings back as it takes them, to ask again with one number changed", :aggregate_failures do
      buy = [{ indicator: "roc", comparator: "is_below", threshold: 30 }, { indicator: "price", comparator: "is_below", compare_indicator: "bollinger_bands", compare_output: "lower" }]
      asked = ask("run_backtest", strategy: "custom_rules", settings: { **oversold[:settings], buy: buy, top_n: 2, rank_by: "weakest", take_profit: 12.5 })["settings"]

      expect(asked).to include("symbols" => %w[S0 S1], "top_n" => 2, "rank_by" => "weakest", "stop_loss" => 10.0, "take_profit" => 12.5)
      expect(asked["buy"]).to match([a_hash_including("indicator" => "roc", "period" => 14, "comparator" => "is_below", "threshold" => 30.0),
                                     a_hash_including("indicator" => "price", "comparator" => "is_below", "compare_indicator" => "bollinger_bands", "compare_period" => 20, "compare_output" => "lower")])
      expect(ask("run_backtest", strategy: "custom_rules", settings: asked)).to include("backtest" => "already asked for", "settings" => asked)
      expect(ask("create_arena_agent", name: "Same", strategy: "custom_rules", settings: asked)["settings"]).to eq(asked)
    end

    it "gives back the category that an agent trades, and says so if it pays no trading costs", :aggregate_failures do
      settings = { category: "stock", buy: oversold[:settings][:buy] }
      expect(ask("create_arena_agent", name: "Stocks", strategy: "custom_rules", settings: settings)["settings"]).to include("category" => "stock")
      expect(ask("list_arena_agents")["agents"].sole).not_to include("trading_costs")

      agent = user.arena_agents.sole
      agent.update!(config: agent.config.merge("frictionless" => true))
      expect(ask("list_arena_agents")["agents"].sole).to include("trading_costs" => false)
    end

    it "says that the prices start later than an early end" do
      expect(refusal_of("run_backtest", strategy: "momentum_5d", settings: { top_n: 2 }, to: "2020-02-28")).to include("Start date", "2025")
    end

    it "answers in French without HTML", :aggregate_failures do
      user.update!(locale: "fr")
      created = ask("create_arena_agent", name: "Marché", strategy: "custom_rules", settings: oversold[:settings])
      backtest = ask("run_backtest", strategy: "market_baseline", settings: { top_n: 2 })

      expect(created).to include("arena_agent" => "created")
      expect(backtest["does"]).to eq([I18n.t("arena.strategies.market_baseline", locale: :fr)])
      expect([created, backtest].to_json).not_to match(/&#?\w+;/)
    end

    it "starts as far back as the strategy can, without a date" do
      expect(ask("run_backtest", strategy: "momentum_5d", settings: { top_n: 2 })).to include("backtest" => "started", "rounds" => "continuous", "from" => a_string_starting_with("2025-01"), "to" => "2025-03-28")
    end

    it "refuses a second one while the first waits or runs, on both plans, without a word about Pro", :aggregate_failures do
      %w[free pro].product(%w[queued running]).each do |plan, status|
        user.update!(plan: plan)
        Arena::Backtest.where(user: user).delete_all
        create(:arena_backtest, user: user, status: status)

        expect(refusal_of("run_backtest", **momentum)).to eq("No backtest was started: You already have a test running. Wait for it to finish.")
        expect(user.arena_backtests.count).to eq(1)
      end
    end

    it "stops a free user at ten in 24 hours, naming the limit, and never a Pro one", :aggregate_failures do
      create_list(:arena_backtest, 10, :succeeded, user: user)

      expect(refusal_of("run_backtest", **momentum))
        .to eq("No backtest was started: you have used the 10 backtests that the free plan allows in 24 hours, on the site and from your assistants. Each one counts for 24 hours. " \
               "Pro has no daily limit: http://www.example.com/pricing")
      user.update!(plan: "pro")
      expect(ask("run_backtest", **momentum)["backtest"]).to eq("started")
    end
  end
end
