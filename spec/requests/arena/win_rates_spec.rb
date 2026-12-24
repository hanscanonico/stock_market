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

  context "with every US stock tested" do
    # By stock: what holding left, then what each strategy left, with its winning and closed trades.
    let(:results) do
      { "KO" => [200_000, [210_000, 9, 10], [90_000, 1, 10]], "PEP" => [100_000, [99_999.6, 8, 10], [150_000, 3, 10]],
        "MCD" => [80_000, [80_000.3, 6, 10], [80_000, 5, 10]], "PG" => [300_000, [120_000, 4, 4], [330_000, 2, 5]] }
    end

    before do
      templates = %w[rsi_30_70 200_day_average].map { |key| Arena::RuleTemplate.find(key) }
      allow(Arena::RuleTemplate).to receive(:all).and_return(templates)
      store("rsi_30_70", "SPY", 9)
      store("rsi_30_70", "QQQ", 8)
      store("200_day_average", "SPY", 3)
      store("200_day_average", "QQQ", 5)
      results.each do |symbol, (holding, *own)|
        create(:stock, symbol: symbol)
        templates.zip(own) do |template, (value, won, closed)|
          create(:arena_stock_result, example_key: template.key, example_symbol: symbol, holding_value: holding,
                                      final_value: value, winning_trades_count: won, closed_trades_count: closed)
        end
      end
      allow(Arena::StockResult).to receive(:stocks).and_return(Asset.where(symbol: results.keys))
    end

    it "opens with the stocks, compared to the dollar, without the tests that closed too few trades", :aggregate_failures do
      get arena_win_rate_path

      expect(text(".arena-lead")).to eq("On 4 US stocks, strategies made more than simply holding in 33% of the tests where they " \
                                        "won more than half of their trades, and in 50% of the others.")
      expect(response.parsed_body.at_css("meta[name=description]")["content"]).to eq(text(".arena-lead"))
      expect(response.parsed_body.at_css("title").text).to start_with("High Win Rate, More Profit? 7 Backtests Compared")
      expect(response.body).to include("33% of the tests that won more than half of their trades lost money, against 50% of the others.")
      expect(text(".arena-notes")).to include("in 7 of the 7 tests on US stocks").and include("not of the table by strategy")
        .and include("bankrupt or were bought are missing")
      expect(response.body).to include("2 well-known strategies, one asset at a time: first on 4 US stocks, then on 2 well-known assets")
    end

    it "sets the results beside the win rates, by group and by strategy", :aggregate_failures do
      get arena_win_rate_path

      expect(rows("Results by win rate"))
        .to eq([["35% or less", "98%", "50%", "50%", "60%", "2"], ["Over 35% to 50%", "105%", "50%", "50%", "60%", "2"],
                ["Over 50% to 70%", "100%", "0%", "100%", "60%", "1"], ["Over 70%", "102%", "50%", "0%", "60%", "2"]])
      expect(rows("Strategy by strategy"))
        .to eq([["Simply holding", "—", "—", "25%", "$150,000"], ["RSI 30 to 70", "79%", "25%", "25%", "$110,000"],
                ["200-day average", "31%", "50%", "50%", "$120,000"]])
    end

    it "answers the same on the Arena's front page, without loading the tests" do
      allow(Arena::StrategyOnStocks).to receive(:new).and_call_original
      get alpha_arena_path

      expect(response.body).to include("made more than simply holding in 33% of the tests")
      expect(Arena::StrategyOnStocks).not_to have_received(:new)
    end

    it "leaves out a strategy that closed no trade" do
      average = Arena::StockResult.where(example_key: "200_day_average")
      average.update_all(closed_trades_count: 0, winning_trades_count: 0)
      Arena::StockResult.where(example_symbol: "MCD").excluding(average).update_all(winning_trades_count: 5)
      get arena_win_rate_path

      expect(rows("Strategy by strategy").map(&:first)).to eq(["Simply holding", "RSI 30 to 70"])
    end

    it "keeps to the former page while every test wins as often" do
      Arena::StockResult.update_all(winning_trades_count: 9, closed_trades_count: 10)
      get arena_win_rate_path

      expect(text(".arena-lead")).to start_with("Of the 2 tests on a single asset")
    end

    it "is translated", :aggregate_failures do
      get "/fr/alpha-arena/win-rate"

      expect(text(".arena-lead")).to eq("Sur 4 actions américaines, les stratégies rapportent plus que la simple conservation dans " \
                                        "33 % des tests où elles gagnent plus d'une transaction sur deux, et dans 50 % des autres.")
      expect(text("[aria-label='Les résultats selon le taux de réussite']")).to include("Ont perdu de l'argent")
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
