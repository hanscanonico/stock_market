# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena strategies on one asset" do
  def store(key, symbol, made, **fields)
    create(:arena_backtest, :example, :often_right, example_key: key, example_symbol: symbol, final_value: 100_000 + (made * 1000),
                                                    total_return_pct: made, **fields)
  end

  def text(css) = response.parsed_body.at_css(css).text.squish

  def rows(heading)
    response.parsed_body.css("[aria-label='#{heading}'] tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  end

  def chart = JSON.parse(response.parsed_body.at_css(".arena-chart")["data-stock-chart-data-value"])

  before do
    store("golden_cross", "BTC-USD", 20, sides: { "2025-03-10" => "buy" })
    store("breakout", "BTC-USD", 2, max_drawdown_pct: -12, equity: [["2025-03-03", 100_000.0], ["2025-04-30", 102_000.0]])
    store("golden_cross", "SPY", 1)
    store("breakout", "SPY", 3)
    store("macd_crossover", "SPY", -4)
    store("golden_cross", "GLD", 30)
  end

  it "opens with the strategy that finished first, for visitors and for search engines", :aggregate_failures do
    get "/alpha-arena/strategies/btc-usd"

    answer = "“Golden cross” finished first of the 2 strategies compared on Bitcoin. It turned $100,000 into $120,000. " \
             "Simply holding made it $105,000."
    expect(text("h1")).to eq("Which trading strategy worked best on Bitcoin?")
    expect(text(".arena-lead")).to eq(answer)
    expect(response.parsed_body.at_css("meta[name=description]")["content"]).to eq(answer)
    expect(text("title")).to start_with("Bitcoin Trading Strategies: 2 Backtests Compared")
    expect(response.body).to include("No strategy fell less than “Breakout”: -12.00% at worst, against -30.00% when holding.")
    expect(response.body).not_to include('content="noindex')
  end

  it "says so if even the best one made less than holding" do
    get "/alpha-arena/strategies/spy"

    expect(text(".arena-lead")).to eq("“Breakout” finished first of the 3 strategies compared on the S&P 500 (SPY), but didn't beat " \
                                      "simply holding. It turned $100,000 into $103,000. Holding made it $105,000.")
  end

  it "ranks the strategies with simply holding, and draws the first, the calmest and holding", :aggregate_failures do
    get "/alpha-arena/strategies/btc-usd"

    expect(rows("The strategies, from best to worst"))
      .to match([["Golden cross bought on Mar 10, 2025", "$120,000", "—", "-20.00%", "90%", "20%"],
                 ["Own Bitcoin only while the 50-day average price is above the 200-day average.", ""],
                 ["Simply holding", "$105,000", "—", "-30.00%", "—", "100%"],
                 ["Breakout no trade yet", "$102,000", "—", "-12.00%", "90%", "20%"],
                 [a_string_starting_with("Buy Bitcoin when the price breaks above"), ""]])
    expect(chart["datasets"].map { |line| line.values_at("label", "data") })
      .to eq([["Golden cross", [100_000, 112_000]], ["Breakout", [100_000, 102_000]], ["Simply holding", [100_000, 105_000]]])
    expect(chart["datasets"].last["name"]).to eq("Holding Bitcoin")
  end

  it "draws one line for a strategy that finished first and fell the least", :aggregate_failures do
    get "/alpha-arena/strategies/spy"

    expect(chart["datasets"].pluck("label")).to eq(["Breakout", "Simply holding"])
    expect(text(".arena-panel")).to include("The strategy that finished first, which also fell the least, and simply holding.")
  end

  it "gives the return per year of tests that ran for at least one" do
    %w[golden_cross breakout].each do |key|
      store(key, "NVDA", 21, starts_on: Date.new(2023, 4, 30), equity: [["2023-04-30", 100_000.0], ["2025-04-30", 121_000.0]],
                             benchmark: [["2023-04-30", 100_000.0], ["2025-04-30", 105_000.0]])
    end
    get "/alpha-arena/strategies/nvda"

    expect(rows("The strategies, from best to worst").filter_map(&:third)).to eq(["+9.99%", "+9.99%", "+2.47%"])
  end

  it "tells how the first one did on the other assets that can be compared", :aggregate_failures do
    get "/alpha-arena/strategies/btc-usd"

    expect(response.parsed_body.text).to include("On the other assets below, “Golden cross” never finished first.")
    expect(rows("Did the winner also win elsewhere?")).to eq([["S&P 500 (SPY)", "Breakout", "2 of 3"]])
    expect(response.parsed_body.css("a[href='/alpha-arena/strategies/spy']")).to be_present
  end

  it "says which strategies are left out because their test covers other days", :aggregate_failures do
    store("rsi_30_70", "BTC-USD", 50, ends_on: Date.new(2025, 4, 29))
    note = "1 other strategy is left out until its next test, because its last one covers other days."

    %w[/alpha-arena/strategies/btc-usd /instruments/BTC-USD].each do |path|
      get path
      expect(response.parsed_body.text.squish).to include("1 of the 2 beat simply holding.").and include(note)
    end
    get "/alpha-arena/strategies/spy"
    expect(response.body).not_to include("left out")
  end

  it "is translated, and linked from the tests and the asset's own page", :aggregate_failures do
    get "/fr/alpha-arena/strategies/btc-usd"
    expect(text("h1").tr("\u00a0", " ")).to eq("Quelle stratégie de trading a le mieux marché sur le bitcoin ?")
    expect(text("title").tr("\u00a0", " ")).to start_with("Stratégies de trading sur le bitcoin : 2 tests comparés")

    %w[/fr/alpha-arena/examples /fr/alpha-arena/examples/golden-cross/btc-usd /fr/instruments/BTC-USD].each do |path|
      get path
      expect(response.parsed_body.css("a[href='/fr/alpha-arena/strategies/btc-usd']")).to be_present
    end
  end

  it "has no page, and no link to one, for an asset without enough to compare", :aggregate_failures do
    %w[gld aapl nope].each do |asset|
      get "/alpha-arena/strategies/#{asset}"
      expect(response).to have_http_status(:not_found)
    end

    %w[/alpha-arena/examples /alpha-arena/examples/golden-cross/gld].each do |path|
      get path
      expect(response.parsed_body.css("a[href='/alpha-arena/strategies/gld']")).to be_empty
    end
  end
end
