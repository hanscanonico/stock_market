# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena", type: :system do
  before { driven_by(:rack_test) }

  it "shows the Alpha Arena link in the navbar" do
    visit root_path

    expect(page).to have_link("Alpha Arena", href: alpha_arena_path)
  end

  it "lists competing agents on the public leaderboard" do
    agent = create(:arena_agent, horizon: "week", name: "Mean Reverter (Week)")
    stock = create(:stock, symbol: "AAA", currency: "USD")
    create(:stock_value, asset: stock, date: Date.current, base_price: 100)
    round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
    create(:arena_position, round: round, asset: stock, shares: 1000)

    visit alpha_arena_path

    expect(page).to have_content("Alpha Arena")
    expect(page).to have_content("Mean Reverter (Week)")
  end

  it "says the results are hypothetical on the leaderboard" do
    visit alpha_arena_path

    expect(page).to have_content("Hypothetical results: no real trades are placed")
  end

  it "pitches the leaderboard as free, permanent and multi-asset with a monkey baseline" do
    visit alpha_arena_path

    expect(page).to have_content("Free to watch")
    expect(page).to have_content("never ends")
    expect(page).to have_content("stocks, ETFs, indexes, crypto, currencies and commodities")
    expect(page).to have_content("reasoning is public")
    expect(page).to have_content("Random Monkey")
    expect(page).to have_content("Nof1")
  end

  it "says the results are hypothetical on an agent page" do
    agent = create(:arena_agent, horizon: "week", slug: "notice-agent")

    visit alpha_arena_agent_path(agent.slug)

    expect(page).to have_content("Hypothetical results: no real trades are placed")
  end

  it "discloses slippage and marks the benchmark on the leaderboard" do
    create(:arena_agent, horizon: "week", strategy_key: "market_baseline", name: "Mr. Market")

    visit alpha_arena_path

    aggregate_failures do
      expect(page).to have_content("Fees Paid counts commission plus slippage")
      expect(page).to have_css("tr", text: /Mr\. Market\s*Benchmark/)
      expect(page).to have_content("Mr. Market is the benchmark")
    end
  end

  context "with an agent that has settled fewer than five rounds" do
    it "leaves the average return blank and says how many rounds it takes" do
      agent = create(:arena_agent, horizon: "week", name: "Rookie")
      create(:arena_round, :settled, agent: agent, rank: 1, return_pct: 42.42)

      visit alpha_arena_path

      aggregate_failures do
        expect(page).to have_no_content("42.42%")
        expect(page).to have_content("Avg Return appears once an agent has settled 5 rounds")
      end
    end
  end

  it "shows a detailed transaction history on the agent page" do
    agent = create(:arena_agent, horizon: "week", name: "Ledger Agent", slug: "ledger-agent")
    stock = create(:stock, symbol: "ZZZ", currency: "USD")
    create(:stock_value, asset: stock, date: Date.current, base_price: 100)
    round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
    create(:arena_trade, round: round, asset: stock, side: "buy", shares: 50, price: 100,
                         cash_delta: -5000, executed_on: Date.current)

    visit alpha_arena_agent_path(agent.slug)

    expect(page).to have_content(I18n.t("arena.agent.transactions"))
    within("#transactions") do
      expect(page).to have_content("ZZZ")
      expect(page).to have_content(I18n.t("arena.agent.buy"))
    end
  end

  it "shows the asset's display name in the positions table" do
    agent = create(:arena_agent, horizon: "week", name: "Position Agent", slug: "position-agent")
    stock = create(:stock, symbol: "PPP", currency: "USD", name: "Raw Name Inc.", custom_name: "Curated Name Inc.")
    create(:stock_value, asset: stock, date: Date.current, base_price: 100)
    round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
    create(:arena_position, round: round, asset: stock, shares: 10)

    visit alpha_arena_agent_path(agent.slug)

    aggregate_failures do
      expect(page).to have_content("Curated Name Inc.")
      expect(page).to have_no_content("Raw Name Inc.")
    end
  end

  context "with a held asset that stopped quoting" do
    it "shows the date its price was last quoted" do
      agent = create(:arena_agent, horizon: "week", name: "Carry Agent", slug: "carry-agent")
      fresh = create(:stock, symbol: "FRESH", currency: "USD")
      create(:stock_value, asset: fresh, date: Date.new(2026, 11, 30), base_price: 100)
      gone = create(:stock, symbol: "GONE", currency: "USD")
      create(:stock_value, asset: gone, date: Date.new(2026, 11, 2), base_price: 60)
      round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
      create(:arena_position, round: round, asset: fresh, shares: 10)
      create(:arena_position, round: round, asset: gone, shares: 10)

      visit alpha_arena_agent_path(agent.slug)

      aggregate_failures do
        expect(find("tr", text: "GONE")).to have_content("Priced as of November 02, 2026")
        expect(find("tr", text: "FRESH")).to have_no_content("Priced as of")
      end
    end
  end

  it "shows prices in the asset's currency and fees and P&L in USD on the agent page" do
    agent = create(:arena_agent, horizon: "year", name: "All Weather", slug: "all-weather-test")
    pair = create(:asset, symbol: "USDCNY=X", currency: "CNY", current_price: 6.67,
                          assetable: build(:assets_foreign_exchange, base_currency: "USD", quote_currency: "CNY"))
    create(:stock_value, asset: pair, date: Date.current, base_price: 6.67)
    round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
    create(:arena_position, round: round, asset: pair, shares: 19_980.02, entry_price: 6.8, entry_usd_price: 1)
    create(:arena_trade, round: round, asset: pair, shares: 19_980.02, price: 6.8, fee: 19.98, cash_delta: -20_000)

    visit alpha_arena_agent_path(agent.slug)

    row = find("tr", text: "USDCNY=X", match: :first)
    aggregate_failures do
      expect(row).to have_content("CN¥6.80")
      expect(row).to have_content("CN¥6.67")
      expect(row).to have_content("$19.98")
      expect(row).to have_content("$0.00")
      expect(row).to have_no_content("$6.80")
      within("#transactions") do
        expect(page).to have_content("CN¥6.80")
        expect(page).to have_content("$19.98")
        expect(page).to have_no_content("$6.80")
      end
    end
  end

  it "links the leaderboard trades count to the agent's transaction history" do
    agent = create(:arena_agent, horizon: "week", name: "Counted Agent", slug: "counted-agent")
    create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000, trades_count: 3)

    visit alpha_arena_path

    expect(page).to have_link("3", href: alpha_arena_agent_path(agent.slug, anchor: "transactions"))
  end

  it "opens on the one-week board" do
    create(:arena_agent, horizon: "two_weeks", name: "Fortnight Agent")
    create(:arena_agent, horizon: "week", name: "Week Agent")

    visit alpha_arena_path

    aggregate_failures do
      expect(page).to have_css(".badge-info", text: "1 Week")
      expect(page).to have_content("Week Agent")
      expect(page).to have_no_content("Fortnight Agent")
    end
  end

  it "switches horizon via the tabs" do
    create(:arena_agent, horizon: "week", name: "Week Agent")

    visit alpha_arena_path
    click_link "2 Weeks"

    expect(page).to have_content(I18n.t("arena.empty"))
    expect(page).to have_no_content("Week Agent")
  end

  it "swaps the leaderboard frame without a full reload", :js do
    create(:arena_agent, horizon: "week", name: "Week Agent")

    visit alpha_arena_path
    expect(page).to have_content("Week Agent")
    click_link "2 Weeks"

    expect(page).to have_content(I18n.t("arena.empty"))
  end

  describe "Claude decision log" do
    let(:agent) { create(:arena_agent, strategy_key: "claude_opus", horizon: "week", name: "Claude Opus (Week)") }
    let(:stock) { create(:stock, symbol: "NVDA", currency: "USD") }

    it "shows each decision's picks with reasons, rationale and model, newest first" do
      create(:arena_decision, agent: agent, as_of: Date.current - 1, rationale: "Older call.",
                              picks: [{ "symbol" => "NVDA", "asset_id" => stock.id, "reason" => "Old reason." }])
      create(:arena_decision, agent: agent, as_of: Date.current, rationale: "Chasing semiconductor strength.",
                              picks: [{ "symbol" => "NVDA", "asset_id" => stock.id, "reason" => "Leads its peers." }])

      visit alpha_arena_agent_path(agent.slug)

      within("#decision-log") do
        expect(page).to have_content(I18n.t("arena.agent.decisions.title"))
        expect(page).to have_link("NVDA", href: instrument_path(symbol: "NVDA"))
        expect(page).to have_content("Leads its peers.")
        expect(page).to have_content("claude-opus-5-5")
        expect(page.text.index("Chasing semiconductor strength.")).to be < page.text.index("Older call.")
      end
    end

    it "explains a failed decision" do
      create(:arena_decision, :failed, agent: agent, as_of: Date.current)

      visit alpha_arena_agent_path(agent.slug)

      within("#decision-log") do
        expect(page).to have_content(I18n.t("arena.agent.decisions.status.failed"))
        expect(page).to have_content(I18n.t("arena.agent.decisions.failed_note"))
        expect(page).to have_no_content("overloaded")
      end
    end

    it "paginates older decisions" do
      12.times { |n| create(:arena_decision, agent: agent, as_of: Date.current - n, rationale: "Call #{n}.") }

      visit alpha_arena_agent_path(agent.slug)

      expect(page).to have_content("Call 0.")
      expect(page).to have_no_content("Call 11.")
    end

    it "is absent from a rule-based agent's page" do
      rules = create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", slug: "momentum-week")

      visit alpha_arena_agent_path(rules.slug)

      expect(page).to have_no_css("#decision-log")
      expect(page).to have_no_content(I18n.t("arena.agent.decisions.title"))
    end
  end
end
