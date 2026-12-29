# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — tested strategies" do
  before do
    create(:arena_backtest, :example, example_key: "golden_cross").tap do |example|
      example.rounds.create!(position: 1, started_on: example.starts_on, status: "open", starting_cash: 100_000,
                             final_value: 112_000, fees_paid: 120, trades_count: 1,
                             trades: [{ executed_on: "2025-03-03", symbol: "AAPL", side: "buy", shares: "10",
                                        price: "100", cash_delta: "-1000", fee: "1" }])
    end
    create(:arena_backtest, :example, example_key: "breakout", final_value: 98_000, total_return_pct: -2,
                                      even_split: [["2025-03-03", 100_000.0], ["2025-04-30", 104_000.0]])
  end

  def others(heading)
    find("h2", text: heading).all(:xpath, "following-sibling::ul[1]//a").to_h { |link| [link.text, URI(link[:href]).path] }
  end

  it "compares the strategies, then opens one with its rules and its trades", :aggregate_failures do
    visit alpha_arena_path
    click_link "Do popular trading strategies beat the market?"

    expect(page).to have_text("Only 1 of 2 beat simply holding.")
    expect(all("tbody tr").map(&:text)).to match([/Golden cross.*\$112,000 \$105,000\s+S&P 500\s+—/m,
                                                  /Breakout.*\$98,000 \$105,000\s+S&P 500\s+\$104,000/m])

    click_link "Golden cross"
    expect(page).to have_css("h1", text: "Golden cross: the strategy, tested")
    expect(page).to have_text("$100,000 became $112,000: $7,000 more than holding the S&P 500 (SPY), which became $105,000.")
    expect(page).to have_text("Buys when its 50-day average is above its 200-day average")
    expect(page).to have_no_text("At the close of")
    expect(page).to have_link(Article.find("golden-cross-death-cross").headline)
    expect(others("Other tested strategies")).to eq("Breakout" => "/alpha-arena/examples/breakout")

    click_link "See its 1 trade"
    expect(page).to have_text("AAPL")
    click_link "← Back to the test"
    expect(page).to have_current_path("/alpha-arena/examples/golden-cross")

    click_link "Change its rules"
    expect(page).to have_css(".category-pill[aria-current]", text: "Golden cross")
    expect(page).to have_text("$100,000 became $112,000 from Mar 3, 2025 to Apr 30, 2025. Holding the S&P 500 (SPY) gave $105,000.")
    expect(page).to have_link("See the full result", href: "/alpha-arena/examples/golden-cross")
  end

  it "opens on a test to change, and leads to one's own", :aggregate_failures, :js do
    %w[dip_in_uptrend golden_cross].each { |key| create(:arena_backtest, :example, example_key: key, example_symbol: "AAPL") }
    visit alpha_arena_path
    click_link "Test a strategy"

    within(".tested-idea") do
      expect(page).to have_text("Buy Apple after a sharp drop in a long rise.")
      click_link "Golden cross"
      expect(page).to have_text("Own Apple only while the 50-day average price is above the 200-day average.")
    end
    expect(page).to have_css("h1", text: "Do popular trading strategies beat the market?")

    click_link "Write your own rules"
    expect(page).to have_css("h1", text: "Test your own rules")
  end

  it "leads from the tests to what a stop-loss did to them, then to a form with one", :aggregate_failures do
    allow(Arena::ExitLimitResult).to receive(:examples).and_return([Arena::Example.find("golden_cross", "SPY")])
    { nil => 200_000, 5 => 180_000, 10 => 150_000, 20 => 200_000 }.each do |stop_loss, value|
      create(:arena_exit_limit_result, stop_loss: stop_loss, final_value: value)
    end
    visit arena_examples_path
    click_link "Do stop-losses work?", exact: false

    expect(page).to have_css("h1", text: "Do stop-losses work?")
    expect(page).to have_css("tbody tr", text: /S&P 500 \(SPY\)\s+\$150,000\s+vs \$200,000/)

    click_link "Test a stop-loss"
    expect(page).to have_field("Sell once it has lost (%)", with: "10")
    expect(page).to have_css(".category-pill[aria-current]", text: "Golden cross")
    expect(page).to have_no_text("See the full result") # that one has no stop-loss
    find("summary", text: "More examples").click
    click_link "Breakout"
    expect(page).to have_field("Sell once it has lost (%)", with: "10")
  end

  it "leads from the tests to what other settings did to them, then to a form", :aggregate_failures do
    allow(Arena::SettingResult).to receive(:examples).and_return([Arena::Example.find("rsi_30_70", "SPY")])
    create(:arena_setting_result, :with_moves, example_key: "rsi_30_70", moved: [100_000, 150_000, 250_000, 300_000] * 3)
    visit arena_examples_path
    click_link "Are the usual indicator settings the best ones?", exact: false

    expect(page).to have_css("h1", text: "Are the usual indicator settings the best ones?")
    expect(page).to have_css("tbody tr", text: /RSI, buy level 30\s+RSI 30 to 70\s+-50.00%\s+with 24/)

    click_link "Test other settings"
    expect(page).to have_css(".category-pill[aria-current]", text: "RSI 30 to 70")
  end

  it "compares the same rules on one asset at a time, then opens one", :aggregate_failures do
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "SPY", sides: { "2025-04-01" => "buy" })
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "BTC-USD", total_return_pct: -10,
                                      final_value: 90_000, max_drawdown_pct: -40)
    create(:arena_backtest, :example, example_key: "breakout", example_symbol: "SPY")
    visit arena_examples_path

    expect(page).to have_text("Only 1 of 2 beat simply holding.")
    expect(page).to have_text("Of 3 tests on a single asset, 2 beat simply holding it and 2 had a smaller worst drop. " \
                              "At the last close, 1 of them held its asset.")
    expect(all(".arena-singles tr").map(&:text)).to match([/Asset Simply holding Golden cross Breakout/i,
                                                           /\(SPY\) \$105,000 \$112,000\s+holding now\s+\$112,000/,
                                                           /Bitcoin \$105,000 \$90,000\s+—/])
    expect(all(".arena-beat-holding").map(&:text)).to eq(["$112,000", "$112,000"])
    expect(find("a.arena-beat-holding", match: :first)["aria-label"])
      .to eq("Golden cross on the S&P 500 (SPY): $112,000, more than holding")

    expect(find_link("$90,000")["aria-label"]).to eq("Golden cross on Bitcoin: $90,000")
    click_link "$90,000"
    expect(page).to have_css("h1", text: "Golden cross on Bitcoin: the strategy, tested")
    expect(page).to have_text("Own Bitcoin only while").and have_text("$15,000 less than simply holding Bitcoin")
    expect(find(".arena-singles tr", text: "Bitcoin")).to have_no_link
    expect(all(".arena-singles tbody th").map(&:text)).to match([/\(SPY\)\s+bought on Apr 1, 2025/, /Bitcoin\s+no trade yet/])
    expect(page).to have_link("$112,000", href: "/alpha-arena/examples/golden-cross/spy")
    expect(page).to have_link("Golden cross: the strategy, tested").and have_no_text("Other strategies on")

    click_link "Change its rules"
    expect(page).to have_css("option[value='BTC-USD'][selected]", visible: :all)
    expect(page).to have_link("See the full result", href: "/alpha-arena/examples/golden-cross/btc-usd")

    visit arena_example_path("golden-cross", "spy")
    expect(others("Other strategies on the S&P 500 (SPY)")).to eq("Breakout" => "/alpha-arena/examples/breakout/spy")
  end

  it "leads from an asset's line to its strategies compared, drawn on a chart", :aggregate_failures, :js do
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "SPY")
    create(:arena_backtest, :example, example_key: "breakout", example_symbol: "SPY", total_return_pct: 2, final_value: 102_000,
                                      max_drawdown_pct: -9)
    visit arena_examples_path
    click_link "S&P 500 (SPY)"

    expect(page).to have_css("h1", text: "Which trading strategy worked best on the S&P 500 (SPY)?")
    expect(all(".arena-singles tbody th").map(&:text)).to match([/Golden cross/, "Simply holding", /Breakout/])
    expect(page).to have_text("The strategy that finished first, the one that fell the least, and simply holding.")
    expect(page).to have_css(".arena-chart canvas[style*='display: block']")

    click_link "Change its rules"
    expect(page).to have_css(".category-pill[aria-current]", text: "Golden cross")
    expect(page).to have_css("option[value='SPY'][selected]", visible: :all)
  end

  it "shows that winning often isn't making more, then one strategy's record", :aggregate_failures do
    create(:arena_backtest, :example, :often_right, example_key: "rsi_30_70", example_symbol: "SPY", total_return_pct: 2,
                                                    final_value: 102_000)
    create(:arena_backtest, :example, :often_right, example_key: "rsi_30_70", example_symbol: "QQQ")
    create(:arena_backtest, :example, :often_right, example_key: "200_day_average", example_symbol: "SPY",
                                                    winning_trades_count: 3)
    create(:arena_backtest, :example, :often_right, example_key: "200_day_average", example_symbol: "QQQ",
                                                    winning_trades_count: 5)
    visit arena_examples_path

    expect(page).to have_css(".arena-answers", text: "Of the 2 tests on a single asset that won more than half of their " \
                                                     "trades, 1 beat simply holding it. Of the 2 that won half or less, 2 did.")
    click_link "Does a high win rate make more money?"

    expect(page).to have_css("h1", text: "Does a high win rate make more money?")
    expect(page).to have_text("“RSI 30 to 70” won most often: 90% of its trades. It turned $100,000 into $102,000. " \
                              "“200-day average” won least often, 30% of the time, and ended with $112,000.")
    expect(page).to have_css(".arena-benchmark-row", text: /Simply holding — — — 100% \$105,000/)
    click_link "$102,000"

    expect(all(".arena-stat").map(&:text))
      .to include(/winning trades\s+90%\s+9 of 10 closed trades/i, /average loss\s+-8\.00%/i, /time invested\s+20%/i)
  end

  it "turns the rules on one asset into an alert", :js do
    example = create(:arena_backtest, :example, example_key: "200_day_average", example_symbol: "SPY")
    user = create(:user)
    login_as(user, scope: :user)
    accept_cookie_consent
    visit arena_example_path(**example.example.path_params)
    click_link "The price crosses above its 200-day average"

    expect(page).to have_text("Filled in for you: Price (close) crosses above SMA (200).")
    expect(find("select[name='indicator_alert[asset_id]']").value).to eq(Asset.find_by(symbol: "SPY").id.to_s)
    click_button "Save"

    expect(page).to have_current_path(indicator_alerts_path)
    expect(page).to have_text("Price (close) crosses above SMA (200)")
    expect(user.indicator_alerts.first).to have_attributes(indicator_kind: "sma", period: 200, comparator: "crosses_below",
                                                           compare_kind: "price")

    user.update!(pro_trial_ends_at: 1.day.ago)
    visit arena_example_path(**example.example.path_params)
    expect(page).to have_link("The price crosses above its 200-day average Pro", href: new_subscription_path)
  end

  it "is linked from the guide that explains the strategy" do
    create(:arena_backtest, :example, example_key: "crypto_trend")
    create(:arena_backtest, :example, example_key: "macd_crossover")
    visit article_path(Article.find("macd-indicator").slug)
    expect(page).to have_link("Crypto trend: the strategy, tested").and have_link("MACD crossover: the strategy, tested")

    visit article_path(Article.find("golden-cross-death-cross").slug(:fr), locale: :fr)

    click_link "Croix dorée\u00a0: la stratégie à l'épreuve"

    expect(page).to have_current_path("/fr/alpha-arena/examples/golden-cross")
    expect(page).to have_text("100 000 $ sont devenus 112 000 $", normalize_ws: true)
  end

  it "stays out of search engines and promises results while there are none", :aggregate_failures do
    Arena::Backtest.delete_all

    visit arena_examples_path
    expect(page).to have_text("The first results are coming soon.").and have_no_css("table")
    expect(page).to have_css("meta[name=robots][content*=noindex]", visible: :all)

    visit new_arena_backtest_path
    expect(page).to have_css("#test_examples a[href*='template=']", count: Arena::RuleTemplate.all.size, visible: :all)
    expect(page).to have_select("What to trade", selected: "Stocks").and have_no_link("See the full result")
  end
end
