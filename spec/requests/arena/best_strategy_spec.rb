# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena best strategy" do
  let(:year) { { starts_on: Date.new(2025, 1, 1), ends_on: Date.new(2026, 1, 1) } }

  # Over 365 days, so the yearly return is the total one, give or take the quarter of a day.
  def store(key, symbol, return_pct, *traits, **fields)
    create(:arena_backtest, :example, *traits, example_key: key, example_symbol: symbol, total_return_pct: return_pct,
                                               final_value: 100_000 + (return_pct * 1_000), benchmark_return_pct: 20,
                                               benchmark_max_drawdown_pct: -40, **year, **fields)
  end

  def text(css) = response.parsed_body.at_css(css).text.squish

  def table(label, part = "tbody")
    region = response.parsed_body.at_css("[aria-label='#{label}']")
    region.css("#{part} tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  end

  context "with several strategies on three assets" do
    before do
      won = { closed_trades_count: 10, days_invested_pct: 80 }
      [["SPY", 15, 5, 1, 0], ["QQQ", 30, 12, 13, 14], ["GLD", 2, 6, 4, 1]].each do |symbol, cross, rsi, breakout, macd|
        store("golden_cross", symbol, cross, **won, winning_trades_count: 4, max_drawdown_pct: -30)
        store("rsi_30_70", symbol, rsi, :often_right, max_drawdown_pct: -10)
        store("breakout", symbol, breakout, closed_trades_count: 3, winning_trades_count: 3, days_invested_pct: 40)
        store("macd_crossover", symbol, macd, **won, winning_trades_count: 5)
      end
    end

    it "opens with the best and what it was worth, for visitors and for search engines", :aggregate_failures do
      get arena_best_strategy_path

      answer = "“Golden cross” did best of 4 strategies. Its average place was 1.7, and it finished in the top 3 on 3 of 3 assets. " \
               "Simply holding the asset still made more on 2 of the 3."
      expect(text(".page-lead")).to eq(answer)
      expect(response.parsed_body.at_css("meta[name=description]")["content"]).to eq(answer)
      expect(response.parsed_body.at_css("title").text).to start_with("Which Trading Strategy Works Best? 4 Ranked on 3 Assets")
      expect(response.body).to include("4 well-known strategies on 3 assets, one at a time, from Jan 1, 2025 to Jan 1, 2026.")
      expect(response.body).not_to include('content="noindex')
    end

    it "ranks them by average place, next to holding", :aggregate_failures do
      get arena_best_strategy_path

      expect(table("The ranking", "thead")).to eq([["Strategy", "Average place", "Beat holding", "Return per year", "In the top 3"]])
      expect(table("The ranking")).to eq([["Simply holding", "—", "—", "+20.01%", "—"],
                                          ["Golden cross", "1.7", "1 of 3", "+15.01%", "3 of 3"],
                                          ["RSI 30 to 70", "2.3", "0 of 3", "+6.00%", "2 of 3"],
                                          ["Breakout", "2.7", "0 of 3", "+4.00%", "3 of 3"],
                                          ["MACD crossover", "3.3", "0 of 3", "+1.00%", "1 of 3"]])
    end

    it "draws what each one made a year, with a line at what holding made", :aggregate_failures do
      get arena_best_strategy_path

      bars = response.parsed_body.at_css(".strategy-bars")
      expect(bars.css("li").map { |row| row.text.squish })
        .to eq(["Simply holding +20.0%", "Golden cross +15.0%", "RSI 30 to 70 +6.0%", "Breakout +4.0%", "MACD crossover +1.0%"])
      expect(bars.at_css("ol")["style"]).to eq("--zero: 0.0%; --at: 100.0%")
      expect(bars.css("li")[1].at_css(".market-bar-room > span")["style"]).to eq("--start: 0.0%; --size: 75.0%")
    end

    it "draws nothing for tests of less than a year, which have no return per year", :aggregate_failures do
      Arena::Backtest.update_all(ends_on: Date.new(2025, 10, 1))
      get arena_best_strategy_path

      expect(table("The ranking").pluck(3).uniq).to eq(["—"])
      expect(response.parsed_body.at_css(".strategy-bars")).to be_nil
    end

    it "gives how each one trades, without a win rate over a handful of trades", :aggregate_failures do
      get arena_best_strategy_path

      expect(table("What sets the best apart").map { |cells| cells.first(3) })
        .to eq([["Simply holding", "100%", "—"], ["Golden cross", "80%", "40%"], ["RSI 30 to 70", "20%", "90%"],
                ["Breakout", "40%", "—"], ["MACD crossover", "80%", "50%"]])
      expect(table("What sets the best apart").map(&:last)).to eq(%w[-40.00% -30.00% -10.00% -20.00% -20.00%])
    end

    it "names the best on each asset, in green where it beat holding", :aggregate_failures do
      get arena_best_strategy_path

      expect(table("The best strategy on each asset")).to eq([["S&P 500 (SPY)", "Golden cross", "+15.01%", "+20.01%"],
                                                              ["Nasdaq-100 (QQQ)", "Golden cross", "+30.02%", "+20.01%"],
                                                              ["Gold (GLD)", "RSI 30 to 70", "+6.00%", "+20.01%"]])
      expect(response.parsed_body.css(".arena-beat-holding").map(&:text)).to eq(["+30.02%"])
      expect(response.parsed_body.css("[aria-label='The best strategy on each asset'] tbody a").first(2).pluck("href"))
        .to eq(["/alpha-arena/strategies/spy", "/alpha-arena/examples/golden-cross/spy"])
    end

    it "speaks French", :aggregate_failures do
      get arena_best_strategy_path(locale: :fr)

      expect(text(".page-lead")).to eq("« Croix dorée » arrive en tête de 4 stratégies. Sa place moyenne est de 1,7, et elle a fini " \
                                       "parmi les 3 premières sur 3 des 3 actifs. Acheter et conserver a tout de même " \
                                       "rapporté plus sur 2 actifs sur 3.")
    end

    it "is linked from the tested strategies, each test and each asset", :aggregate_failures do
      [arena_examples_path, arena_example_path("breakout", "spy"), arena_asset_strategies_path("spy")].each do |path|
        get path
        expect(response.body).to include(%(href="#{arena_best_strategy_path}"))
      end
    end
  end

  context "with six strategies" do
    let(:keys) { %w[golden_cross 200_day_average ema_9_21 rsi_30_70 breakout rsi_2] }

    # +invested+ is each strategy's share of the time on the median asset, less on one and more on another.
    def store_all(invested, holding: 20)
      { "SPY" => 0, "QQQ" => -9, "GLD" => 3 }.each do |symbol, gap|
        keys.zip(invested).each_with_index do |(key, share), i|
          store(key, symbol, 12 - i, days_invested_pct: share + gap, closed_trades_count: 3, benchmark_return_pct: holding)
        end
      end
    end

    it "explains the order by the time invested", :aggregate_failures do
      store_all([70, 80, 60, 30, 20, 10])
      get arena_best_strategy_path

      expect(response.body).to include("The top 3 were invested 70% of the time. For the last 3, it was 20%.", "Most of these assets climbed a lot")
    end

    it "doesn't where both ends were invested about as much, or where the assets fell", :aggregate_failures do
      store_all([24, 24, 24, 20, 20, 20])
      get arena_best_strategy_path
      expect(response.body).not_to match(/were invested|climbed a lot/)

      Arena::Backtest.destroy_all
      store_all([70, 80, 60, 30, 20, 10], holding: -20)
      get arena_best_strategy_path
      expect(response.body).not_to include("climbed a lot")
      expect(text(".page-lead")).to end_with("It also made more than simply holding the asset on every asset.")
    end
  end

  context "with four strategies on four assets" do
    let(:keys) { %w[golden_cross 200_day_average breakout rsi_30_70] }

    before { %w[SPY QQQ GLD TLT].each { |symbol| keys.each_with_index { |key, i| store(key, symbol, 12 - i, max_drawdown_pct: nil) } } }

    it "waits to rank a new strategy until it was tested on most of the assets", :aggregate_failures do
      store("rsi_2", "SPY", 50)
      get arena_best_strategy_path

      expect(text(".page-lead")).to start_with("“Golden cross” did best of 4 strategies. Its average place was 1.0")
      expect(response.body).not_to include("2-day RSI")
    end

    it "leaves out an asset where a strategy couldn't be compared", :aggregate_failures do
      Arena::Backtest.find_by!(example_key: "golden_cross", example_symbol: "TLT").update!(ends_on: Date.new(2025, 12, 1))
      get arena_best_strategy_path

      expect(table("The best strategy on each asset").map(&:first)).to eq(["S&P 500 (SPY)", "Nasdaq-100 (QQQ)", "Gold (GLD)"])
      expect(table("The ranking").second).to eq(["Golden cross", "1.0", "0 of 3", "+12.01%", "3 of 3"])
    end

    it "gives level strategies the same place, then puts the higher return first" do
      Arena::Backtest.where(example_key: "200_day_average").update_all(final_value: 112_000)
      store("ema_9_21", "SPY", 50) # not on enough assets to count
      get arena_best_strategy_path

      expect(table("The ranking").map { |cells| cells.first(2) })
        .to eq([["Simply holding", "—"], ["Golden cross", "1.0"], ["200-day average", "1.0"], ["Breakout", "3.0"], ["RSI 30 to 70", "4.0"]])
    end
  end

  it "sends visitors to the tested strategies until three assets can be ranked, without a link back", :aggregate_failures do
    %w[SPY QQQ].product(%w[golden_cross breakout rsi_2 rsi_30_70]).each { |symbol, key| store(key, symbol, 5) }
    get arena_best_strategy_path
    expect(response).to redirect_to(arena_examples_path)

    get arena_examples_path
    expect(response.body).not_to include(arena_best_strategy_path)
  end
end
