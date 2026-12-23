# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena win rates" do
  def store(key, symbol, won, **fields)
    create(:arena_backtest, :example, :often_right, example_key: key, example_symbol: symbol, winning_trades_count: won, **fields)
  end

  def text(css) = response.parsed_body.at_css(css).text.squish

  def rows(heading)
    response.parsed_body.css("[aria-label='#{heading}'] tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  end

  context "with enough tests" do
    before do
      store("rsi_30_70", "SPY", 9, total_return_pct: -47.5, final_value: 52_500)
      store("rsi_30_70", "QQQ", 8, total_return_pct: -47.5, final_value: 52_500)
      store("200_day_average", "SPY", 3, average_win_pct: 17.84, average_loss_pct: -1.39)
      store("200_day_average", "QQQ", 5, max_drawdown_pct: -40)
      store("golden_cross", "SPY", 3, closed_trades_count: 4)
    end

    it "opens with the count, for visitors and for search engines", :aggregate_failures do
      get arena_win_rate_path

      answer = "Of the 2 tests on a single asset that won more than half of their trades, 0 beat simply holding it. " \
               "Of the 2 that won half or less, 2 did."
      expect(text(".arena-lead")).to eq(answer)
      expect(response.parsed_body.at_css("meta[name=description]")["content"]).to eq(answer)
      expect(response.parsed_body.at_css("title").text).to start_with("High Win Rate, More Profit? 4 Backtests Compared")
      expect(response.body).not_to include('content="noindex')
    end

    it "sets the results beside the win rates, by group, on the S&P 500 and for every test", :aggregate_failures do
      get arena_win_rate_path

      expect(rows("Results by win rate").map { |cells| cells.first(4) })
        .to eq([["35% or less", "107%", "1", "1"], ["Over 35% to 50%", "107%", "1", "1"], ["Over 70%", "50%", "0", "2"]])
      expect(response.body).to include("the median final amount was 107% of what holding the asset left")
      expect(rows("Win rates on the S&P 500").map { |cells| cells.values_at(1, 5) })
        .to eq([["—", "$105,000"], ["90%", "$52,500"], ["30%", "$112,000"]])
      expect(rows("The win rate of every test")).to eq([["S&P 500 (SPY)", "3 of 4", "90%", "30%"],
                                                        ["Nasdaq-100 (QQQ)", "—", "80%", "50%"]])
      expect(response.parsed_body.css("[aria-label='The win rate of every test'] thead th").map { |cell| cell.text.squish })
        .to eq(["Asset", "Golden cross", "RSI 30 to 70", "200-day average"])
    end

    it "marks the tests that beat holding, in words too" do
      get arena_win_rate_path

      expect(response.parsed_body.css("a.arena-beat-holding[aria-label*='beat holding']").pluck("aria-label"))
        .to include("200-day average on the S&P 500 (SPY): 30%, and it beat holding")
    end

    it "explains why with the tests' own figures", :aggregate_failures do
      get arena_win_rate_path

      expect(text(".arena-notes")).to include("“200-day average” won 30% of its trades. Its average win was +17.84%, its average loss -1.39%.")
      expect(text(".arena-notes")).to include("it was smaller than when holding in 3 of these 4 tests.")
    end

    it "is translated, and linked from the tests in the same language", :aggregate_failures do
      get "/fr/alpha-arena/win-rate"
      expect(text("h1")).to eq("Gagner plus souvent rapporte-t-il plus\u00a0?".squish)
      expect(text(".arena-lead")).to include("la simple conservation est battue 0 fois. Sur les 2 autres, elle est battue 2 fois.")

      %w[/fr/alpha-arena/examples /fr/alpha-arena/examples/golden-cross/spy].each do |path|
        get path
        expect(response.parsed_body.css("a[href='/fr/alpha-arena/win-rate']")).to be_present
      end
    end
  end

  it "sends visitors to the tests until there is enough to compare", :aggregate_failures do
    store("rsi_30_70", "SPY", 9)
    store("200_day_average", "SPY", 3)
    get arena_win_rate_path
    expect(response).to redirect_to(arena_examples_path)

    get arena_examples_path
    expect(response.parsed_body.css("a[href='#{arena_win_rate_path}']")).to be_empty
    expect(Sitemaps::DocumentService.call(fresh: true)).not_to include("alpha-arena/win-rate")
  end
end
