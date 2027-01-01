# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena on a phone", :js do
  before { driven_by(:selenium_chrome_headless) }

  after { clear_emulated_width }

  let(:agent) { create(:arena_agent, horizon: "week", name: "Breakout Hunter", slug: "breakout-hunter-week") }
  let(:spy) { create(:etf, symbol: "SPY") }
  let(:stock) { create(:stock, symbol: "PANW", name: "Palo Alto Networks Inc.", currency: "USD") }

  # How far each table's content runs past its frame, in pixels.
  def cut_off
    page.evaluate_script(
      "[...document.querySelectorAll('.assets-table-container')].map(e => e.scrollWidth - e.clientWidth)"
    )
  end

  # The columns that the header and each row take up on screen, once per table.
  def columns_shown
    page.evaluate_script(<<~JS)
      [...document.querySelectorAll(".assets-table")].map((table) => [...new Set([...table.rows].map((row) =>
        [...row.cells].filter((cell) => cell.checkVisibility()).reduce((sum, cell) => sum + cell.colSpan, 0)))])
    JS
  end

  def columns_by_width(paths)
    [390, 1024].map do |width|
      emulate_width(width)
      paths.map do |path|
        visit path
        columns_shown
      end
    end
  end

  # Where the rules stand on the screen, and the height of the examples above them.
  def rules_and_examples
    page.evaluate_script(<<~JS)
      [document.querySelector("#rules").getBoundingClientRect().top, document.querySelector(".arena-examples").offsetHeight]
    JS
  end

  def record_tests
    [nil, "SPY", "BTC-USD"].product(%w[golden_cross breakout]) do |symbol, key|
      create(:arena_backtest, :example, example_key: key, example_symbol: symbol)
    end
  end

  def record_stop_losses
    allow(Arena::ExitLimitResult).to receive(:examples).and_return([Arena::Example.find("golden_cross", "SPY")])
    [nil, 5, 10, 20].each { |percent| create(:arena_exit_limit_result, stop_loss: percent) }
  end

  it "keeps the headers of the tests in step with their rows on a phone and on a wide screen" do
    record_tests
    record_stop_losses
    paths = [arena_examples_path, arena_example_path("golden-cross"), arena_asset_strategies_path("spy"), arena_stop_loss_path]

    expect(columns_by_width(paths)).to eq([[[[4], [4]], [[4], [4]], [[3], [3]], [[6], [2]]],
                                           [[[8], [4]], [[4], [5]], [[6], [3]], [[7], [2]]]])
  end

  it "names each line of a chart at its end, on an axis in thousands", :aggregate_failures do
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "SPY")
    create(:arena_backtest, :example, example_key: "breakout", example_symbol: "SPY", total_return_pct: 2, final_value: 102_000)
    emulate_width(390)
    visit arena_asset_strategies_path("spy")
    price_chart_id

    expect(written_on_the_chart.map(&:first)).to include("Golden cross", "$112,000", "Holding SPY", "$105,000")
    expect(read_price_chart("chart.legend.options.display")).to be(false)
    expect(read_price_chart("chart.scales.y.ticks.map(({ label }) => label)")).to include("$100K")
  end

  it "leaves the time invested out of the win rates on one asset on a phone", :aggregate_failures do
    { "rsi_30_70" => 9, "200_day_average" => 3 }.to_a.product(%w[SPY QQQ]) do |(key, won), symbol|
      create(:arena_backtest, :example, :often_right, example_key: key, example_symbol: symbol, winning_trades_count: won)
    end

    expect(columns_by_width([arena_win_rate_path])).to eq([[[[5], [5], [3]]], [[[5], [6], [3]]]])
    emulate_width(390)
    expect(cut_off).to all(eq(0))
  end

  it "opens the form at the rules to change", :aggregate_failures do
    record_tests
    emulate_width(390)
    visit arena_example_path("golden-cross")
    click_link "Change its rules"

    expect(page).to have_css("h2#rules", text: "Your rules")
    expect(page).to have_current_path(/#rules\z/, url: true)
    expect(page.evaluate_script("document.querySelector('#rules').getBoundingClientRect().top")).to be_between(61, 120)
  end

  it "keeps the rules in place while the examples above them change", :aggregate_failures do
    record_tests
    emulate_width(390)
    visit new_arena_backtest_path(template: "golden_cross", anchor: "rules")
    expect(page).to have_link("See the full result")
    place, height = rules_and_examples

    first(".arena-rule select[name$='[indicator_kind]']").select("Relative Strength Index (RSI)")
    expect(page).to have_no_link("See the full result")
    expect(rules_and_examples).to match([be_within(1).of(place), be < height])
  end

  # Under 16 pixels, an iPhone zooms in on the field that is tapped.
  it "writes the fields of the rules large enough for a phone" do
    emulate_width(390)
    visit new_arena_backtest_path(template: "golden_cross")
    expect(page).to have_css(".arena-rule .form-select")

    sizes = page.evaluate_script("[...document.querySelectorAll('.arena-rule :is(input, select)')].map(e => parseFloat(getComputedStyle(e).fontSize))")
    expect(sizes).to all(be >= 16)
  end

  {
    nil => { gain: "$37,832.16", paid: /1,419.5931 at \$466.61/, trade: /Buy 1,419.5931 at \$466.61/ },
    "fr" => { gain: /37.832,16.\$/, paid: /1.419,5931 à 466,61.\$/, trade: /Achat de 1.419,5931 à 466,61.\$/ }
  }.each do |locale, texts|
    context "with an agent that holds a stock and trades (#{locale || 'en'})" do
      let(:gain) { texts[:gain] }
      let(:paid) { texts[:paid] }
      let(:trade) { texts[:trade] }

      before do
        create(:stock_value, asset: stock, date: Date.current, base_price: 493.26)
        5.times { |week| create(:arena_round, :on_record, agent: agent, rank: 1, return_pct: -11.98, day: Date.current - 10 - (week * 7)) }
        [Date.current - 10, Date.current].each { |day| create(:stock_value, asset: spy, date: day, base_price: 681.92) }
        round = create(:arena_round, agent: agent, cash_balance: 0)
        create(:arena_position, round: round, asset: stock, shares: 1419.5931, entry_price: 466.61)
        create(:arena_trade, round: round, asset: stock, shares: 1419.5931, price: 466.61, cash_delta: -662_396.34)
        value_round(round)
      end

      it "shows the gain, the price paid and the amount of each trade without scrolling sideways", :aggregate_failures do
        emulate_width(360)
        visit alpha_arena_agent_path("breakout-hunter-week", locale: locale)

        expect(page).to have_css("td", text: gain)
        expect(page).to have_css("td", text: /PANW\s*Palo Alto Networks Inc.\s*#{paid}/)
        expect(page).to have_css("#transactions td", text: /PANW\s*#{trade}/)
        expect(cut_off).to eq([0, 0, 0])
        expect(columns_shown).to eq([[3], [4], [3]])
      end

      it "fits the leaderboard and the finished rounds", :aggregate_failures do
        emulate_width(360)
        visit alpha_arena_path(locale: locale)
        expect(page).to have_css(".arena-benchmark-row")
        expect(cut_off).to eq([0])
        expect(columns_shown).to eq([[5]])

        visit arena_results_path(horizon: "week", locale: locale)
        expect(page).to have_css("td", text: "Breakout Hunter")
        expect(cut_off).to all(eq(0))
        expect(columns_shown).to all(eq([4]))

        click_link href: %r{/results/week/}, match: :first
        expect(page).to have_css("h1", text: /20\d\d/)
        expect(cut_off).to eq([0])
        expect(columns_shown).to eq([[4]])
      end
    end

    context "with a signed-in user who tested a strategy (#{locale || 'en'})" do
      let(:user) { create(:user, locale: locale || "en") }
      let(:backtest) { create(:arena_backtest, :own_rules, user: user, horizon: "month", benchmark_return_pct: 5348.38) }

      before do
        trade = { "executed_on" => "2025-03-04", "side" => "buy", "symbol" => "NVDA", "shares" => "41818.3444", "price" => "2.3901",
                  "fee" => "49.98", "cash_delta" => "-100000.0" }
        create(:arena_backtest, user: user, status: "running")
        backtest.rounds.create!(position: 1, started_on: Date.new(2025, 3, 3), ends_on: Date.new(2025, 5, 31), status: "open",
                                starting_cash: 100_000, final_value: 258_651.77, return_pct: 158.65, fees_paid: 1437.32, trades_count: 1, trades: [trade])
        login_as user, scope: :user
        emulate_width(360)
      end

      it "fits the user's tests, their rounds and their trades", :aggregate_failures do
        visit arena_backtests_path
        expect(page).to have_css("tbody tr:last-child .badge, tbody tr:first-child .badge", text: locale ? "En cours" : "Running")
        expect(page).to have_css("td", text: locale ? /Manches.: 1 mois\s*Du 3 mars au 30 avril 2025/ : /Rounds: 1 month\s*Mar 3 to Apr 30, 2025/)
        expect(cut_off).to eq([0])
        expect(columns_shown).to eq([[3]])

        visit arena_backtest_path(backtest)
        expect(page).to have_css("#rounds td", text: locale ? "Du 3 mars au 30 avril 2025" : "Mar 3 to Apr 30, 2025")
        expect(cut_off).to all(eq(0))

        visit arena_backtest_round_path(backtest, 1)
        expect(page).to have_css("td", text: locale ? /NVDA\s*Achat de 41.818,3444 à 2,3901/ : /NVDA\s*Buy 41,818.3444 at 2.3901/)
        expect(cut_off).to eq([0])
        expect(columns_shown).to eq([[3]])
      end

      it "keeps their headers in step with their rows on a phone and on a wide screen" do
        paths = [arena_backtests_path, arena_backtest_path(backtest, anchor: "rounds"), arena_backtest_round_path(backtest, 1)]

        expect(columns_by_width(paths).map { |tables| tables.map(&:last) }).to eq([[[3], [4], [3]], [[5], [5], [7]]])
      end
    end

    it "fits the tests of the strategies, with the asset's own drop beside the strategy's (#{locale || 'en'})", :aggregate_failures do
      record_tests
      emulate_width(390)

      visit arena_examples_path(locale: locale)
      expect(cut_off.first).to eq(0)
      expect(columns_shown.first).to eq([4])

      visit arena_example_path("golden-cross", locale: locale)
      expect(page).to have_css(".arena-singles td", text: locale ? /-20,00.%\s*conservé.: -30,00.%/ : /-20.00%\s*holding: -30.00%/)
      expect(cut_off).to all(eq(0))
      expect(columns_shown).to all(eq([4]))

      visit arena_asset_strategies_path("spy", locale: locale)
      expect(page).to have_css(".arena-benchmark-row")
      expect(cut_off).to all(eq(0))
      expect(columns_shown).to all(eq([3]))
    end
  end
end
