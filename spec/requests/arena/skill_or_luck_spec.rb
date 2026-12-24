# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena tests against random dates" do
  let(:strategies) { %w[golden_cross rsi_30_70 breakout macd_crossover] }
  let(:symbols) { %w[SPY QQQ GLD TLT BTC-USD] }

  # Twenty tests, from the first strategy on the first asset to the last on the last.
  def store(shares)
    strategies.product(symbols).zip(shares) do |(key, symbol), share|
      create(:arena_backtest, :example, :often_right, example_key: key, example_symbol: symbol, random_beaten_pct: share,
                                                      random_median_value: 104_000)
    end
  end

  def text(css) = response.parsed_body.at_css(css).text.squish.gsub(/[[:space:]]/, " ")

  def rows(heading)
    response.parsed_body.css("[aria-label='#{heading}'] tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  end

  context "with about as many rare tests as luck gives" do
    before { store([10, 20, 30, 40, 99.9, 60, 70, 80, 90, 50, 0, 10, 20, 30, 40, 45, 46, 47, 48, 49]) }

    it "opens with the count beside what luck gives, for visitors and for search engines", :aggregate_failures do
      get "/alpha-arena/skill-or-luck"

      answer = "Of 20 tests on a single asset, 1 did better than 95% of the same trades made on random dates. Luck alone would " \
               "give about 1. Taken together, the tests don't show that these strategies pick better days than chance."
      expect(text(".arena-lead")).to eq(answer)
      expect(response.parsed_body.at_css("meta[name=description]")["content"]).to eq(answer)
      expect(text("title")).to start_with("Skill or Luck? 20 Backtests Against Random Dates")
      expect(response.body).not_to include('content="noindex')
    end

    it "gives the rare tests, then each strategy and each asset from the highest typical share", :aggregate_failures do
      get "/alpha-arena/skill-or-luck"

      expect(rows("The tests that did better than 95% of random dates"))
        .to eq([["Golden cross on Bitcoin 10 closed trades", "99%", "$112,000", "$104,000"]])
      expect(rows("Strategy by strategy")).to eq([["RSI 30 to 70", "70%", "5 of 5", "0 of 5"], ["MACD crossover", "47%", "0 of 5", "0 of 5"],
                                                  ["Golden cross", "30%", "1 of 5", "1 of 5"], ["Breakout", "20%", "0 of 5", "0 of 5"]])
      expect(rows("Asset by asset").first).to eq(["Bitcoin", "49%", "2 of 4", "1 of 4"])
      expect(response.body).to include("“RSI 30 to 70” comes first: its typical share is 70%, and 5 of its 5 tests")
        .and include("But with 4 strategies compared")
    end

    it "gives the share of every test, and marks the rare ones in words too", :aggregate_failures do
      create(:arena_backtest, :example, example_key: "rsi_2", example_symbol: "SPY")
      get "/alpha-arena/skill-or-luck"

      expect(rows("Every test against random dates").first).to eq(["S&P 500 (SPY)", "10%", "0%", "60%", "—", "45%"])
      expect(response.parsed_body.css("a.arena-beat-holding").pluck("aria-label"))
        .to eq(["Golden cross on Bitcoin: 99%, which chance rarely reaches"])
    end

    it "speaks French", :aggregate_failures do
      get "/fr/alpha-arena/skill-or-luck"

      expect(text(".arena-lead"))
        .to eq("Sur 20 tests portant sur un seul actif, 1 a fait mieux que 95 % des mêmes achats et ventes à des dates tirées au " \
               "hasard. La chance seule en donnerait environ 1. Dans l'ensemble, les tests ne montrent pas que ces " \
               "stratégies choisissent mieux leurs jours que le hasard.")
      expect(response.body).to include("5 de ses 5 tests ont fait mieux")
      expect(text("h1")).to eq("Les stratégies de trading choisissent-elles mieux leurs jours que le hasard ?")
    end

    it "puts the figures in the file of the tests" do
      get "/alpha-arena/single-asset.csv"
      line = CSV.parse(response.body, headers: true).find { |row| row.values_at("strategy", "symbol") == ["Golden cross", "BTC-USD"] }

      expect(line.to_h).to include("random_dates_beaten_pct" => "99.9", "random_dates_middle_amount" => "104000.0")
    end
  end

  context "with rare tests on one asset" do
    before { store([96, 10, 20, 30, 40, 98, 10, 20, 30, 40, 97, 10, 20, 30, 40, 10, 10, 20, 30, 40]) }

    it "lists them from the rarest, and warns that they aren't separate proofs", :aggregate_failures do
      get "/alpha-arena/skill-or-luck"

      expect(rows("The tests that did better than 95% of random dates").pluck(1)).to eq(%w[98% 97% 96%])
      expect(response.body).to include("3 of these 3 tests are on one asset: S&amp;P 500 (SPY).")
    end

    it "leaves out the warning for two" do
      Arena::Backtest.where(example_symbol: "SPY", example_key: "breakout").update!(random_beaten_pct: 10)
      get "/alpha-arena/skill-or-luck"

      expect(response.body).not_to include("separate proofs")
    end
  end

  context "with far more rare tests than luck gives, all on two assets" do
    before { store([96, 97, 10, 20, 30] * 4) }

    it "says why that proves nothing", :aggregate_failures do
      get "/alpha-arena/skill-or-luck"
      expect(text(".arena-lead")).to include("8 did better than 95%").and include("many of them share an asset or a strategy")

      get "/fr/alpha-arena/skill-or-luck"
      expect(text(".arena-lead")).to include("8 ont fait mieux que 95 %").and include("beaucoup d'entre eux partagent un actif")
    end
  end

  context "without a rare test" do
    before { store([60, 10, 41, 42, 40, *Array.new(15, 10)]) }

    it "agrees its French verbs", :aggregate_failures do
      get "/fr/alpha-arena/skill-or-luck"

      expect(text(".arena-lead")).to include("aucun n'a fait mieux que 95 %")
      expect(response.body).to include("et 1 de ses 5 tests a fait mieux que la moitié")

      Arena::Backtest.where(random_beaten_pct: 60).update!(random_beaten_pct: 45)
      get "/fr/alpha-arena/skill-or-luck"
      expect(response.parsed_body.text).to include("et aucun de ses 5 tests n'a fait mieux que la moitié")
    end
  end

  context "with two strategies on the same typical share" do
    before { store([*Array.new(5, 70.4), *Array.new(5, 70.1), *Array.new(10, 30)]) }

    it "says of neither that it comes first" do
      get "/alpha-arena/skill-or-luck"

      expect(response.body).not_to include("comes first")
    end
  end

  it "waits for enough tests" do
    store([97, 98, 99])
    Arena::Backtest.where(example_key: "breakout").update!(random_beaten_pct: nil)

    get "/alpha-arena/skill-or-luck"
    expect(response).to redirect_to("/alpha-arena/examples")
  end
end
