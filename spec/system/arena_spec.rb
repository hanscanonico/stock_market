# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena" do
  before do |example|
    driven_by(example.metadata[:js] ? :selenium_chrome_headless : :rack_test)
  end

  # The S&P 500's row has one blank cell for the columns every screen shows and one for the others.
  def blank_benchmark_columns = page.all(".arena-benchmark-row td[colspan]").sum { |cell| cell[:colspan].to_i }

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

    expect(page).to have_text("Alpha Arena")
    expect(page).to have_text("Mean Reverter (Week)")
  end

  it "says the results are hypothetical on the leaderboard" do
    visit alpha_arena_path

    expect(page).to have_text("Hypothetical results: no real trades are placed")
  end

  it "asks whether a strategy can beat the S&P 500 and names what the agents trade" do
    visit alpha_arena_path

    aggregate_failures do
      expect(page).to have_css("h1", text: "Can any strategy beat the S&P 500?")
      expect(page).to have_text("stocks, ETFs, indexes, crypto and commodities")
      expect(page).to have_no_text("currencies")
    end
  end

  it "answers above the chart, then says who is ahead in the round under way", :aggregate_failures do
    start = Date.current - 4
    { "claude_opus" => 1000, "random_monkey" => -500 }.each do |key, daily|
      round = create(:arena_round, agent: create(:arena_agent, horizon: "week", strategy_key: key, name: key.humanize), started_on: start)
      5.times { |day| create(:arena_snapshot, round: round, date: start + day, total_value: 100_000 + (daily * day)) }
    end
    seed_asset_values(create(:etf, symbol: "SPY"), [start, Date.current]) { |_, index| { close: [500, 550][index] } }

    visit alpha_arena_path

    expect(page).to have_css("h2", text: "No Claude model has beaten the S&P 500 since #{I18n.l(start, format: :session)}")
    expect(page).to have_css("h2 + p", exact_text: "Every Claude model did better than the monkey that picks at random. Each round's result rolls into the next.")
    expect(page).to have_css("h2", text: "Who is ahead in the round that began #{I18n.l(start, format: :session)}")
    expect(page).to have_css("nav[aria-label='Round length']", text: /Rounds of\s+1 week/)
    expect(page).to have_link("What Claude holds now, and why", href: arena_stock_picks_path)
  end

  it "says the results are hypothetical on an agent page" do
    agent = create(:arena_agent, horizon: "week", slug: "notice-agent")

    visit alpha_arena_agent_path(agent.slug)

    expect(page).to have_text("Hypothetical results: no real trades are placed")
  end

  it "discloses slippage and scores every agent against the S&P 500" do
    round = create(:arena_round, agent: create(:arena_agent, horizon: "week", name: "Chaser"), started_on: Date.current - 3)
    create(:arena_snapshot, round: round, date: Date.current, total_value: 105_000)
    spy = create(:etf, symbol: "SPY")
    create(:stock_value, asset: spy, date: Date.current - 3, base_price: 500)
    create(:stock_value, asset: spy, date: Date.current, base_price: 510)

    visit alpha_arena_path

    aggregate_failures do
      expect(page).to have_css("details", text: /How the figures are worked out.*Returns are net of trading costs\. These are commission plus slippage/m)
      expect(page).to have_css("tr", text: /S&P 500 \(SPY\).*\+2\.00%/m)
      expect(page).to have_css("tr", text: /Chaser.*\+5\.00%\s*\+3\.00 pts/m)
      expect(page).to have_css("td.text-success", text: "+3.00 pts")
    end
  end

  it "gives average returns once an agent has settled five rounds, and leaves a newer agent's blank", :aggregate_failures do
    create(:stock_value, asset: create(:etf, symbol: "SPY"), date: Date.current, base_price: 500)
    veteran = create(:arena_agent, horizon: "week", name: "Veteran")
    value_round(create(:arena_round, agent: veteran, started_on: Date.current))
    rookie = create(:arena_agent, horizon: "week", name: "Rookie")
    [veteran, rookie].product([1, 2, 3, 4]).each do |agent, weeks|
      create(:arena_round, :on_record, agent: agent, day: Date.current - (weeks * 7), rank: 1, return_pct: 42.42)
    end

    visit alpha_arena_path
    expect(page).to have_css("thead th", count: 8)
    expect(blank_benchmark_columns).to eq(5)
    expect(page).to have_no_css("tr", text: "42.42%")
    expect(page).to have_no_text("Avg return")

    create(:arena_round, :on_record, agent: veteran, day: Date.current - 35, rank: 1, return_pct: 42.42)
    visit alpha_arena_path
    expect(page).to have_css("thead th", count: 9)
    expect(blank_benchmark_columns).to eq(6)
    expect(page).to have_css("tr", text: "42.42%", count: 1)
    expect(page).to have_text("Avg return appears once an agent has finished 5 full rounds")
  end

  it "shows a detailed transaction history on the agent page" do
    agent = create(:arena_agent, horizon: "week", name: "Ledger Agent", slug: "ledger-agent")
    stock = create(:stock, symbol: "ZZZ", currency: "USD")
    create(:stock_value, asset: stock, date: Date.current, base_price: 100)
    round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
    create(:arena_trade, round: round, asset: stock, side: "buy", shares: 50, price: 100,
                         cash_delta: -5000, executed_on: Date.current)

    visit alpha_arena_agent_path(agent.slug)

    expect(page).to have_text(I18n.t("arena.agent.transactions"))
    within("#transactions") do
      expect(page).to have_text("ZZZ")
      expect(page).to have_text(I18n.t("arena.agent.buy"))
    end
  end

  it "shows the asset's display name in the positions table" do
    agent = create(:arena_agent, horizon: "week", name: "Position Agent", slug: "position-agent")
    stock = create(:stock, symbol: "PPP", currency: "USD", name: "Raw Name Inc.", custom_name: "Curated Name Inc.")
    create(:stock_value, asset: stock, date: Date.current, base_price: 100)
    round = create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000)
    create(:arena_position, round: round, asset: stock, shares: 10)
    value_round(round)

    visit alpha_arena_agent_path(agent.slug)

    aggregate_failures do
      expect(page).to have_text("Curated Name Inc.")
      expect(page).to have_no_text("Raw Name Inc.")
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
      value_round(round)

      visit alpha_arena_agent_path(agent.slug)

      aggregate_failures do
        expect(find("tr", text: "GONE")).to have_text("Priced as of November 2, 2026")
        expect(find("tr", text: "FRESH")).to have_no_text("Priced as of")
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
    value_round(round)

    visit alpha_arena_agent_path(agent.slug)

    row = find("tr", text: "USDCNY=X", match: :first)
    aggregate_failures do
      expect(row).to have_text("CN¥6.80")
      expect(row).to have_text("CN¥6.67")
      expect(row).to have_text("$19.98")
      expect(row).to have_text("$0.00")
      expect(row).to have_no_text("$6.80")
      within("#transactions") do
        expect(page).to have_text("CN¥6.80")
        expect(page).to have_text("$19.98")
        expect(page).to have_no_text("$6.80")
      end
    end
  end

  it "shows an agent's rule, its edge over the S&P 500 and its settled rounds" do
    agent = create(:arena_agent, horizon: "week", strategy_key: "momentum_5d", slug: "chaser")
    create(:arena_round, :on_record, agent: agent, day: Date.current - 10, rank: 2, return_pct: 4,
                                     benchmark_return_pct: 1.5, final_value: 104_000)
    create(:arena_round, :on_record, horizon: "week", day: Date.current - 10, rank: 1, return_pct: 9)
    create(:arena_round, :on_record, agent: agent, day: Date.current - 17, started_on: (Date.current - 17).end_of_week - 1)
    round = create(:arena_round, agent: agent, started_on: Date.current - 3, cash_balance: 105_000)
    [100_000, 105_000].each_with_index do |value, index|
      create(:arena_snapshot, round: round, date: Date.current - 3 + (index * 3), total_value: value)
    end
    spy = create(:etf, symbol: "SPY")
    create(:stock_value, asset: spy, date: Date.current - 3, base_price: 500)
    create(:stock_value, asset: spy, date: Date.current, base_price: 510)

    visit alpha_arena_agent_path(agent.slug)

    aggregate_failures do
      expect(page).to have_text("Buys the strongest recent performers")
      expect(page).to have_text("Lookback (days): 5")
      expect(page).to have_css(".arena-stat", text: /Return\s*\+5\.00%/)
      expect(page).to have_css(".arena-stat", text: /vs S&P 500\s*\+3\.00 pts/)
      expect(page).to have_css("#track-record", text: "Full rounds that beat the S&P 500: 1 of 1.")
      expect(all("#track-record tbody tr").map(&:text))
        .to match([/\d{4} 2 of 2\s*\+4\.00%\s*\+1\.50%\s*\+2\.50 pts/, /Not a full round/])
    end
  end

  it "leads from an agent to the same strategy over another length of round", :aggregate_failures do
    %w[week year].each { |horizon| create(:arena_agent, horizon: horizon, strategy_key: "momentum_5d", slug: "chaser-#{horizon}") }

    visit alpha_arena_agent_path("chaser-week")
    within("nav[aria-label='Round length']") { click_link "1 year" }

    expect(page).to have_current_path(alpha_arena_agent_path("chaser-year"))
    expect(page).to have_css("nav[aria-label='Round length'] a[aria-current=page]", text: "1 year")
  end

  it "pages through a long transaction history" do
    agent = create(:arena_agent, horizon: "year", slug: "busy")
    round = create(:arena_round, agent: agent)
    30.times { |n| create(:arena_trade, round: round, asset: create(:stock, symbol: "T#{n}"), executed_on: Date.current - n) }

    visit alpha_arena_agent_path(agent.slug)

    within("#transactions") do
      expect(page).to have_text("T0")
      expect(page).to have_no_text("T29")
      click_link "2"
    end
    expect(page).to have_css("#transactions", text: "T29")
  end

  it "draws the agent's curve against the S&P 500", :js do
    agent = create(:arena_agent, horizon: "week", slug: "drawn")
    round = create(:arena_round, agent: agent, started_on: Date.current - 3)
    create(:arena_snapshot, round: round, date: Date.current - 3, total_value: 100_000)
    create(:arena_snapshot, round: round, date: Date.current, total_value: 105_000)
    create(:stock_value, asset: create(:etf, symbol: "SPY"), date: Date.current - 3, base_price: 500)

    visit alpha_arena_agent_path(agent.slug)

    labels = page.document.synchronize do
      chart = page.evaluate_script("window.Chart?.getChart(document.querySelector('.arena-chart canvas'))?.data.datasets.map(d => d.label)")
      chart || raise(Capybara::ElementNotFound)
    end
    expect(labels).to eq([agent.name, "S&P 500 (SPY)"])
  end

  it "links the leaderboard trades count to the agent's transaction history" do
    agent = create(:arena_agent, horizon: "week", name: "Counted Agent", slug: "counted-agent")
    create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000, trades_count: 3)

    visit alpha_arena_path

    expect(page).to have_link("3", href: alpha_arena_agent_path(agent.slug, anchor: "transactions"))
  end

  it "opens on the board that has run longest, of those with a finished round" do
    { "week" => 3, "month" => 20 }.each do |horizon, days|
      agent = create(:arena_agent, horizon: horizon, name: "#{horizon.capitalize} Agent")
      create(:arena_round, :on_record, agent: agent, day: Date.current - 60, rank: 1, return_pct: 0)
      create(:arena_round, agent: agent, started_on: Date.current - days)
    end
    create(:arena_round, agent: create(:arena_agent, horizon: "year", name: "Year Agent"), started_on: Date.current - 100)

    visit alpha_arena_path

    aggregate_failures do
      expect(page).to have_css(".tab-link[aria-current]", text: "1 month")
      expect(page).to have_css("tbody tr", count: 1, text: /Month Agent.*0 of 1/m)
      expect(page).to have_css(".assets-table thead th", count: 8)
    end
  end

  it "shows a first round without empty columns, with the day each latecomer joined and the last finished week" do
    create(:arena_round, agent: create(:arena_agent, horizon: "year", name: "Founder"), started_on: Date.current - 20)
    create(:arena_round, agent: create(:arena_agent, horizon: "year", name: "Newcomer"), started_on: Date.current - 9)
    create(:arena_round, :settled, horizon: "week", started_on: Date.current - 10, rank: 1)
    spy = create(:etf, symbol: "SPY")
    [20, 0].each { |days| create(:stock_value, asset: spy, date: Date.current - days, base_price: 500) }
    Arena::Round.status_open.each { |round| value_round(round) }

    visit alpha_arena_path(horizon: "year")

    aggregate_failures do
      expect(page).to have_css(".assets-table thead th", count: 6)
      expect(blank_benchmark_columns).to eq(3)
      expect(page).to have_no_text("Avg return")
      expect(page).to have_css("tr", text: /Newcomer.*Joined on/m)
      expect(page).to have_no_css("tr", text: /Founder.*Joined on/m)
      expect(page).to have_text("Last finished round (1 week), ")
      expect(page).to have_link(I18n.t("arena.results.see"), href: %r{/week/})
    end
  end

  it "switches horizon via the tabs" do
    create(:arena_agent, horizon: "week", name: "Week Agent")

    visit alpha_arena_path
    click_link "2 weeks"

    expect(page).to have_text(I18n.t("arena.empty"))
    expect(page).to have_no_text("Week Agent")
  end

  it "swaps the leaderboard frame without a full reload", :js do
    create(:arena_agent, horizon: "week", name: "Week Agent")

    visit alpha_arena_path
    expect(page).to have_text("Week Agent")
    click_link "2 weeks"

    expect(page).to have_text(I18n.t("arena.empty"))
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
        expect(page).to have_text(I18n.t("arena.agent.decisions.title"))
        expect(page).to have_link("NVDA", href: instrument_path(symbol: "NVDA"))
        expect(page).to have_text("Leads its peers.")
        expect(page).to have_text("Claude Opus 5.5")
        expect(page.text.index("Chasing semiconductor strength.")).to be < page.text.index("Older call.")
      end
    end

    it "says what the agent then traded that day, in whichever of its rounds" do
      disney = create(:stock, symbol: "DIS")
      [Date.current, Date.current - 1, Date.current - 2].each { |day| create(:arena_decision, agent: agent, as_of: day) }
      ended = create(:arena_round, agent: agent, started_on: Date.current - 7, status: "settled")
      create(:arena_trade, round: ended, asset: disney, executed_on: Date.current - 1)
      round = create(:arena_round, agent: agent, started_on: Date.current)
      create(:arena_trade, round: round, asset: stock, executed_on: Date.current)
      create(:arena_trade, round: round, asset: disney, side: "sell", executed_on: Date.current)

      visit alpha_arena_agent_path(agent.slug)

      expect(all("#decision-log article").map { |entry| entry.text[/Bought.*|No trade/] })
        .to eq(["Bought NVDA · Sold DIS", "Bought DIS", "No trade"])
    end

    it "folds the picks away, except the newest decision's", :js do
      2.times do |n|
        create(:arena_decision, agent: agent, as_of: Date.current - n, rationale: "Call #{n}.",
                                picks: [{ "symbol" => "NVDA", "asset_id" => stock.id, "reason" => "Reason #{n}." }])
      end

      visit alpha_arena_agent_path(agent.slug)

      expect(page).to have_text("Call 1.").and have_text("Reason 0.").and have_no_text("Reason 1.")
      within(all("#decision-log article").last) { find("summary", text: "Ranked picks (1)").click }
      expect(page).to have_text("Reason 1.")
    end

    it "explains a failed decision" do
      create(:arena_decision, :failed, agent: agent, as_of: Date.current)

      visit alpha_arena_agent_path(agent.slug)

      within("#decision-log") do
        expect(page).to have_text(I18n.t("arena.agent.decisions.failed_note"))
        expect(page).to have_no_text("No trade")
        expect(page).to have_no_text("overloaded")
      end
    end

    it "paginates older decisions" do
      12.times { |n| create(:arena_decision, agent: agent, as_of: Date.current - n, rationale: "Call #{n}.") }

      visit alpha_arena_agent_path(agent.slug)

      expect(page).to have_text("Call 0.")
      expect(page).to have_no_text("Call 11.")
      expect(page).to have_select("items", selected: "5")
    end

    it "shows the page size in use, even one typed in the address", :aggregate_failures do
      12.times { |n| create(:arena_decision, agent: agent, as_of: Date.current - n) }

      visit alpha_arena_agent_path(agent.slug, items: 11)

      expect(page).to have_css("#decision-log article", count: 11)
      expect(page).to have_select("items", selected: "11", options: %w[5 10 11 25 50])
    end

    it "pages apart from the trades: its page size leaves theirs alone" do
      round = create(:arena_round, agent: agent, started_on: Date.current)
      3.times { |n| create(:arena_trade, round: round, asset: stock, executed_on: Date.current - n) }
      stub_const("Arena::AgentPage::TRADES_PER_PAGE", 2)

      visit alpha_arena_agent_path(agent.slug, items: 100, trades_page: 2)

      expect(page).to have_css("#transactions tbody tr", count: 1)
    end

    it "leads to each model's newest decision from the page on their record" do
      create(:arena_decision, agent: agent, as_of: Date.current - 1, rationale: "Older call.")
      create(:arena_decision, agent: agent, as_of: Date.current, rationale: "Chasing semiconductor strength.",
                              picks: [{ "symbol" => "NVDA", "asset_id" => stock.id, "reason" => "Leads its peers." }])

      visit alpha_arena_path
      within("footer") { click_link I18n.t("arena.claude.nav") }

      expect(page).to have_css("h1", text: I18n.t("arena.claude.headline"))
      expect(page).to have_text("Chasing semiconductor strength.").and have_no_text("Older call.")
      click_link "Everything Claude Opus (Week) decided"
      expect(page).to have_current_path(alpha_arena_agent_path(agent.slug)).and have_text("Older call.")
    end

    it "is absent from a rule-based agent's page" do
      rules = create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", slug: "momentum-week")

      visit alpha_arena_agent_path(rules.slug)

      expect(page).to have_no_css("#decision-log")
      expect(page).to have_no_text(I18n.t("arena.agent.decisions.title"))
    end
  end
end
