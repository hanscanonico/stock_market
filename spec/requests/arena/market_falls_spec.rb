# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena market falls" do
  # A fall of 25% regained at +2%, then one of 10% under way.
  let(:days) { %w[2025-03-03 2025-03-10 2025-03-20 2025-04-01 2025-04-30] }
  let(:holding) { [100_000.0, 75_000.0, 102_000.0, 110_000.0, 99_000.0] }

  def store(key, symbol, values, **fields)
    create(:arena_backtest, :example, example_key: key, example_symbol: symbol, equity: days.zip(values),
                                      benchmark: days.zip(holding), **fields)
  end

  def text(css) = response.parsed_body.at_css(css).text.squish

  def rows(label)
    response.parsed_body.css("[aria-label='#{label}'] tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  end

  context "with an asset that fell by a quarter" do
    before do
      store("golden_cross", "SPY", [100_000.0, 74_000.0, 90_000.0, 97_000.0, 90_000.0])
      store("breakout", "SPY", [100_000.0, 95_000.0, 101_000.0, 101_000.0, 101_000.0])
      store("breakout", "QQQ", [100_000.0, 97_000.0, 103_000.0, 101_000.0, 101_000.0], total_return_pct: 1)
    end

    it "opens with the count, for visitors and for search engines", :aggregate_failures do
      get arena_market_falls_path

      answer = "In falls of 20% or more, the strategies lost less than holding in 2 of 3 cases. " \
               "When the price was back at its old high, they were ahead of holding in 1 of 3."
      expect(text(".arena-lead")).to eq(answer)
      expect(response.parsed_body.at_css("meta[name=description]")["content"]).to eq(answer)
      expect(response.body).to include("2 well-known strategies on 2 assets", "Falls found: 2.")
      expect(response.body).not_to include('content="noindex')
    end

    it "compares each strategy with holding, from the smallest fall to the largest" do
      get arena_market_falls_path

      expect(rows("Results by strategy")).to eq([["Simply holding", "-25.00%", "—", "+2.00%", "—"],
                                                 ["Breakout", "-4.00%", "2 of 2", "+2.00%", "1 of 2"],
                                                 ["Golden cross", "-26.00%", "0 of 1", "-10.00%", "0 of 1"]])
    end

    it "shows the S&P 500's falls one by one, newest first", :aggregate_failures do
      get arena_market_falls_path

      headings = response.parsed_body.css("[aria-label='Falls of the S&P 500'] thead th").map { |cell| cell.text.squish }
      expect(headings).to eq(["Strategy", "Apr 2025 to Apr 2025 not back yet", "Mar 2025 to Mar 2025 back Mar 2025"])
      expect(rows("Falls of the S&P 500")).to eq([["Simply holding", "-10.00%", "-25.00% then +2.00%"],
                                                  ["Breakout", "0.00%", "-5.00% then +1.00%"],
                                                  ["Golden cross", "-7.22%", "-26.00% then -10.00%"]])
    end

    it "speaks French" do
      get arena_market_falls_path(locale: :fr)

      expect(text(".arena-lead")).to eq("Dans les chutes de 20 % ou plus, les stratégies ont moins perdu que l'actif simplement conservé " \
                                        "dans 2 cas sur 3. Une fois le prix revenu à son ancien sommet, elles faisaient mieux " \
                                        "que lui dans 1 cas sur 3.")
    end

    it "is linked from the tested strategies, each test and each asset", :aggregate_failures do
      [arena_examples_path, arena_example_path("breakout", "spy"), arena_asset_strategies_path("spy")].each do |path|
        get path
        expect(response.body).to include(%(href="#{arena_market_falls_path}"))
      end
    end
  end

  it "doesn't count a strategy that stayed invested as better than holding, whatever the rounding noise" do
    store("golden_cross", "SPY", [100_000.0, 75_000.000004, 102_000.000004, 110_000.0, 99_000.0])
    get arena_market_falls_path

    expect(rows("Results by strategy").last).to eq(["Golden cross", "-25.00%", "0 of 1", "+2.00%", "0 of 1"])
  end

  it "measures every test over the newest one's falls, without the ones an older test doesn't cover", :aggregate_failures do
    store("golden_cross", "SPY", [100_000.0, 80_000.0, 90_000.0, 97_000.0, 90_000.0])
    create(:arena_backtest, :example, example_key: "breakout", example_symbol: "SPY",
                                      equity: days.first(2).zip([100_000.0, 95_000.0]), benchmark: days.first(2).zip(holding))
    get arena_market_falls_path

    expect(rows("Results by strategy").map(&:first)).to eq(["Simply holding", "Golden cross"])
    expect(response.body).not_to include("Mar 2025 to Mar 2025 <span class=\"block font-normal\">not back yet")
  end

  context "without a deep fall" do
    before { store("breakout", "SPY", [100_000.0] * 5, benchmark_max_drawdown_pct: -19.9) }

    it "sends visitors to the tested strategies, without a link back", :aggregate_failures do
      get arena_market_falls_path
      expect(response).to redirect_to(arena_examples_path)

      get arena_examples_path
      expect(response.body).not_to include(arena_market_falls_path)
    end
  end
end
