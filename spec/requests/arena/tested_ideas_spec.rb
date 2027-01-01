# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena::TestedIdeas" do
  before { create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "AAPL", sides: { "2025-04-01" => "buy" }) }

  def get_in_frame(path, frame = "tested_idea") = get(path, headers: { "Turbo-Frame" => frame })
  def text = response.parsed_body.text.tr("\u00a0\u202f", " ").squish
  def links = response.parsed_body.css(".choice-card-next a").to_h { [it.text, it["href"]] }

  it "gives the home page's frame the short version, and anyone else the whole test", :aggregate_failures do
    get_in_frame "/alpha-arena/examples/golden-cross/aapl"
    expect(response.parsed_body.css("turbo-frame#tested_idea").size).to eq(1)
    expect(text).to include("Own Apple only while the 50-day average price is above the 200-day average. Yes: it did better than simply holding Apple.",
                            "What $100,000 became, trading costs included Golden cross $112,000 down 20% at worst",
                            "Simply holding $105,000 down 30% at worst always invested", "Month by month, Mar 3 to Apr 30, 2025",
                            "At the close of Apr 30, 2025, it held Apple, bought on Apr 1, 2025.")
    expect(response.parsed_body.at_css("h1")).to be_nil

    create(:arena_stock_result, example_symbol: "AAPL")
    get "/alpha-arena/examples/golden-cross/aapl"
    expect(response.parsed_body.at_css("h1").text).to eq("Golden cross on Apple: the strategy, tested")
  end

  it "says what the strategy waits for once it has sold, and before its first trade", :aggregate_failures do
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "SPY", sides: { "2025-04-01" => "buy", "2025-04-08" => "sell" })
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "NVDA")

    get_in_frame "/alpha-arena/examples/golden-cross/spy"
    expect(text).to include("At the close of Apr 30, 2025, it was waiting for its next chance to buy the S&P 500 (SPY), after selling on Apr 8, 2025.")

    get_in_frame "/alpha-arena/examples/golden-cross/nvda"
    expect(text).to include("At the close of Apr 30, 2025, it had not bought Nvidia yet.")
  end

  it "keeps the exact rules and the trades one click away" do
    create(:arena_backtest, :example, :often_right, example_key: "golden_cross", example_symbol: "SPY")
    get_in_frame "/alpha-arena/examples/golden-cross/spy"

    expect(response.parsed_body.css(".tested-idea-exact li").map(&:text))
      .to eq(["Buys when its 50-day average is above its 200-day average", "Sells when that stops being true",
              "It bought and sold 10 times, and 9 of those trades made money."])
  end

  it "speaks French on the French address", :aggregate_failures do
    get_in_frame "/fr/alpha-arena/examples/golden-cross/aapl"

    expect(text).to include("Oui : elle a rapporté plus que de simplement conserver Apple.", "Croix dorée 112 000 $ jusqu'à 20 % de baisse")
    expect(response.parsed_body.at_css("a[aria-current]")["href"]).to eq("/fr/alpha-arena/examples/golden-cross/aapl")
  end

  it "has none for a test that hasn't run, doesn't exist or isn't on the home page", :aggregate_failures do
    create(:arena_backtest, :example, example_key: "breakout", example_symbol: "AAPL")
    create(:arena_stock_result, example_symbol: "PEP")

    %w[golden-cross/nvda no-such-idea/aapl breakout/aapl golden-cross/pep golden-cross/stocks].each do |test|
      get_in_frame "/alpha-arena/examples/#{test}"

      expect(response).to have_http_status(:not_found), test
    end
  end

  it "gives a guide the strategies that the guide explains, in its own frame", :aggregate_failures do
    { "macd_crossover" => "AAPL", "crypto_trend" => "AAPL", "breakout" => "AAPL" }.each do |key, symbol|
      create(:arena_backtest, :example, example_key: key, example_symbol: symbol)
    end

    get_in_frame "/alpha-arena/examples/macd-crossover/aapl", "guide_idea"
    expect(response.parsed_body.css("turbo-frame#guide_idea .is-idea a").map(&:text)).to eq(["Crypto trend", "MACD crossover"])
    expect(text).to include("Would it have worked?")

    get_in_frame "/fr/alpha-arena/examples/breakout/aapl", "guide_idea"
    expect(response.parsed_body.css("turbo-frame#guide_idea .is-idea")).to be_empty
    expect(text).to include("Cassure : est-ce que ça aurait marché ?")
  end

  it "adds to a guide what the strategy did on every US stock of the weekly study", :aggregate_failures do
    path = "/alpha-arena/examples/golden-cross/aapl"
    get_in_frame path, "guide_idea"
    expect(text).not_to include("one at a time")

    store_screen_studies(Arena::TestedIdea::IDEAS.index_with(0).merge("golden_cross" => 1))
    get_in_frame path, "guide_idea"
    expect(text).to include("Tested on 4 US stocks one at a time, it made more than simply holding on 25% of them.")
    expect(response.parsed_body.at_css(".tested-idea-stocks a").to_h)
      .to include("href" => "/alpha-arena/examples/golden-cross#on_stocks", "data-turbo-frame" => "_top")

    get_in_frame "/fr#{path}", "guide_idea"
    expect(text).to include("Sur 4 actions américaines testées une à une, la stratégie a rapporté plus que de simplement conserver l'action dans 25 % des cas.")

    get_in_frame path
    expect(text).not_to include("one at a time")
  end

  it "has no search box while no stock can be looked up" do
    create(:arena_stock_result, example_symbol: "PEP")
    get_in_frame "/alpha-arena/examples/golden-cross/aapl"

    expect(response.parsed_body.at_css("#tested_stock")).to be_nil
  end

  context "with a stock of the weekly tests" do
    before do
      create(:stock, symbol: "KO", name: "The Coca-Cola Company")
      create(:arena_stock_result, :charted)
    end

    it "shows the test, and what to do next with it", :aggregate_failures do
      get_in_frame "/alpha-arena/examples/golden-cross/ko"

      expect(text).to include("No: simply holding The Coca-Cola Company did better.", "Golden cross $150,000 down 20% at worst invested 60% of the time",
                              "Month by month, Oct 21 to Dec 21, 2026", "It bought and sold 10 times, and 4 of those trades made money.")
      expect(text).not_to include("At the close of", "Email me")
      expect(response.parsed_body.css(".is-asset a").map { [it.text, it["aria-current"]] }).to eq([["Apple", nil], ["KO", "true"]])
      expect(links).to eq("Change these rules" => new_arena_backtest_path(template: "golden_cross", config: { symbols: ["KO"] }, anchor: "rules"),
                          "All 11 strategies on KO" => instrument_path("KO", anchor: "asset-strategy-tests-title"))
    end

    it "calls no loss a success, even next to a deeper one", :aggregate_failures do
      create(:arena_stock_result, :charted, example_key: "rsi_30_70", final_value: 80_000, holding_value: 60_000)
      get_in_frame "/alpha-arena/examples/rsi-30-70/ko"
      expect(text).to include("No: it lost money, though less than simply holding The Coca-Cola Company.")

      get_in_frame "/fr/alpha-arena/examples/rsi-30-70/ko"
      expect(text).to include("Non : elle a perdu de l'argent, mais moins qu'en conservant simplement The Coca-Cola Company.")
    end

    it "leads to the tests on the stock's page anyone who opens the link in a new tab", :aggregate_failures do
      get "/fr/alpha-arena/examples/golden-cross/ko"
      expect(response).to redirect_to("/fr/instruments/KO#asset-strategy-tests-title")

      %w[golden-cross/pep no-such-idea/ko].each do |test|
        get "/alpha-arena/examples/#{test}"
        expect(response).to have_http_status(:not_found), test
      end
    end

    it "suggests the tested assets alone, each with the same idea", :aggregate_failures do
      create(:stock, symbol: "CCEP", name: "Coca-Cola Europacific Partners PLC")
      get "/alpha-arena/examples/golden-cross/stocks?q=coca"

      expect(response.parsed_body.css("turbo-frame#tested_stocks [role=option]").map { [it.at_css(".quick-search-symbol").text, it["href"]] })
        .to eq([%w[KO /alpha-arena/examples/golden-cross/ko]])
      expect(response.headers["X-Robots-Tag"]).to eq("noindex")

      get "/alpha-arena/examples/golden-cross/stocks?q=europacific"
      expect(text).to eq("No tested asset matches “europacific”. The tests cover US stocks with more than ten years of prices, a few funds and Bitcoin.")
    end
  end
end
