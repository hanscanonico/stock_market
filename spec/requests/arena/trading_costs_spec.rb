# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena trading costs" do
  def store(key, symbol, orders:, final_value: 200_000, fee: 100)
    test = create(:arena_backtest, :example, example_key: key, example_symbol: symbol, final_value: final_value,
                                             starts_on: Date.new(2023, 1, 1), ends_on: Date.new(2025, 1, 1))
    trades = Array.new(orders) { { side: "buy", cash_delta: -100_000, fee: fee } }
    test.rounds.create!(position: 1, started_on: test.starts_on, status: "open", starting_cash: 100_000, fees_paid: 0,
                        trades_count: orders, trades: trades)
  end

  def lead = response.parsed_body.at_css(".arena-lead").text.squish

  def rows(label)
    response.parsed_body.css(%([aria-label="#{label}"] tbody tr)).map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  end

  context "with tests that traded" do
    before do
      store("golden_cross", "SPY", orders: 2)
      store("macd_crossover", "SPY", orders: 100, final_value: 105_000)
      store("macd_crossover", "QQQ", orders: 200, final_value: 90_000)
    end

    it "opens with what costs took, for visitors and for search engines", :aggregate_failures do
      get arena_trading_costs_path

      answer = "At 0.25% an order, trading costs would cut the final amount by 22% in the typical test. " \
               "Without any cost, 3 of 3 tests would beat simply holding, against 1 at 0.25%."
      expect(lead).to eq(answer)
      expect(response.parsed_body.at_css("meta[name=description]")["content"]).to eq(answer)
      expect(response.body).to include("2 well-known strategies on 2 assets, one at a time, from Jan 1, 2023 to Jan 1, 2025.")
      expect(response.body).not_to include('content="noindex')
    end

    it "gives each level of cost, then each strategy from the calmest to the busiest", :aggregate_failures do
      get arena_trading_costs_path

      expect(rows("Results by cost per order")).to include(["0.00%", "0%", "3 of 3"], ["0.25%", "22%", "1 of 3"])
      expect(response.body).to include("0.45% on bitcoin and nothing on holding: 3 of 3 beat it that way.")
      expect(rows("Money lost to costs, by strategy"))
        .to eq([["Golden cross", "1.0", "0%", "0%", "1%"], ["MACD crossover", "74.9", "7%", "31%", "51%"]])
    end

    it "names the test that lost the most and what it would have reached", :aggregate_failures do
      get arena_trading_costs_path

      costliest = response.parsed_body.css("p").find { |paragraph| paragraph.text.start_with?("The test that lost the most") }
      expect(costliest.text).to include("MACD crossover on the Nasdaq-100 (QQQ), with 200 orders at about 0.10% each. It ended at $90,000.",
                                        "it would have reached $109,937.")
      expect(costliest.at_css("a")["href"]).to eq("/alpha-arena/examples/macd-crossover/qqq")
    end

    it "lets readers look up their own number of orders, and never says that everything is lost" do
      get "/fr/alpha-arena/trading-costs"

      expect(rows("Argent perdu selon le nombre d'ordres et les frais par ordre"))
        .to include(["12", "6 %", "11 %", "26 %", "45 %"], ["250", "71 %", "92 %", "> 99 %", "> 99 %"])
    end
  end

  it "sends visitors to the tested strategies until several have traded" do
    store("golden_cross", "SPY", orders: 2)
    get arena_trading_costs_path

    expect(response).to redirect_to(arena_examples_path)
  end
end
