# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena strategies next to buy and hold" do
  # By stock: what holding left, then what the two strategies left.
  let(:stocks) do
    { "KO" => [80_000, 90_000, 70_000], "PEP" => [150_000, 150_000.3, 160_000], "MCD" => [300_000, 120_000, 110_000],
      "NVDA" => [2_000_000, 400_000, 130_000] }
  end

  def table_rows(index)
    response.parsed_body.css("table")[index].css("tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  end

  def paragraphs = response.parsed_body.css("p").map { |paragraph| paragraph.text.squish }

  before do
    templates = %w[golden_cross breakout].map { |key| Arena::RuleTemplate.find(key) }
    allow(Arena::RuleTemplate).to receive(:all).and_return(templates)
    allow(Arena::StockResult).to receive(:stocks).and_return(create(:stock).then { Asset.all })
    stocks.each do |symbol, (holding, *values)|
      templates.zip(values, [-20, -30.04]).each do |template, value, drop|
        create(:arena_stock_result, example_key: template.key, example_symbol: symbol, final_value: value,
                                    max_drawdown_pct: drop, holding_value: holding)
      end
    end
  end

  it "opens with how often the strategies made more than holding, to the dollar", :aggregate_failures do
    get arena_buy_and_hold_path

    answer = "On 4 US stocks over ten years, 2 well-known strategies made more than simply holding in 25% of the 8 tests."
    expect(response.parsed_body.at_css(".page-lead").text.squish).to eq(answer)
    expect(response.parsed_body.at_css("meta[name=description]")["content"]).to eq(answer)
    expect(response.parsed_body.at_css("title").text).to start_with("Do Trading Strategies Beat Buy and Hold? 4 Stocks Tested")
    expect(response.body).not_to include('content="noindex')
  end

  it "splits the tests by what holding the stock did" do
    get arena_buy_and_hold_path

    expect(table_rows(0)).to eq([["Lost money", "1", "50%"], ["Gained, but didn't double", "1", "50%"],
                                 ["Made 2 to 4 times the money", "1", "0%"], ["Made 4 times the money or more", "1", "0%"]])
  end

  it "gives each strategy beside holding", :aggregate_failures do
    get arena_buy_and_hold_path

    expect(table_rows(1)).to eq(
      [["Simply holding", "—", "$225,000", "$632,500", "25%", "—", "100%"],
       ["Golden cross", "25%", "$135,000", "$190,000", "25%", "100%", "60%"],
       ["Breakout", "25%", "$120,000", "$117,500", "25%", "0%", "60%"]]
    )
  end

  it "counts a worst drop smaller by a hundredth of a percent, and no equal one" do
    { "golden_cross" => -30, "breakout" => -29.99 }.each do |key, drop|
      Arena::StockResult.where(example_key: key).update_all(max_drawdown_pct: drop)
    end
    get arena_buy_and_hold_path

    expect(table_rows(1).pluck(5)).to eq(["—", "0%", "100%"])
  end

  it "explains it with the period's own figures" do
    get arena_buy_and_hold_path

    expect(paragraphs).to include(
      a_string_including("The best 1 of the 4 brought 89% of what holding all of them made."),
      a_string_including("75% of them ended the period higher."),
      "On 2 of the 4 stocks, none of the 2 strategies made more than holding.",
      a_string_including("in 50% of the tests. In 50% of those, the price of that calm was a smaller final amount.")
    )
  end

  it "says how many of the calmer tests that made less did better than a mix of the stock and cash that fell as much" do
    { "KO" => 85_000, "PEP" => 140_000, "MCD" => 110_000, "NVDA" => 500_000 }.each do |symbol, mix|
      Arena::StockResult.where(example_key: "golden_cross", example_symbol: symbol).update_all(same_fall_value: mix)
    end
    Arena::StockResult.where(example_key: "breakout", example_symbol: "KO").update_all(max_drawdown_pct: -20, same_fall_value: 75_000)
    get arena_buy_and_hold_path

    expect(paragraphs).to include(a_string_ending_with("a smaller final amount. But holding less of the stock does that too. Of the " \
                                                       "tests that made less than holding with a smaller worst drop, 33% did better " \
                                                       "than a mix of the stock and cash that fell as much, its share picked afterwards and its cash earning nothing."))
  end

  it "waits for each calmer test's mix before counting them" do
    Arena::StockResult.where(example_key: "golden_cross", example_symbol: "MCD").update_all(same_fall_value: 110_000)
    get arena_buy_and_hold_path

    expect(response.body).not_to include("holding less of the stock does that too")
  end

  it "estimates what interest on the waiting cash would have changed", :aggregate_failures do
    Arena::StockResult.where(example_key: "breakout").update_all(days_invested_pct: 0)
    get arena_buy_and_hold_path
    expect(response.body).to include("the strategies that are often out of the market would have ended higher.")

    bills = create(:interest_rate, symbol: "^IRX")
    { "2017-01-03" => 1, "2026-01-05" => 5 }.each do |date, rate|
      create(:stock_value, asset: bills, date: date, open: rate, high: rate, low: rate, close: rate)
    end
    get arena_buy_and_hold_path
    expect(response.parsed_body.css("li").map { |item| item.text.squish }).to include(
      "The money waiting in cash earns nothing. Short-term US rates averaged 3.0% a year over the period. With that " \
      "interest, the strategies would have made more than holding in about 50% of the tests instead of 25%. “Breakout”, " \
      "the strategy that waits the most, would typically have ended near $161,000 instead of $120,000."
    )
  end

  context "when holding them all lost money" do
    it "says nothing of the best stocks' part", :aggregate_failures do
      Arena::StockResult.update_all(holding_value: 90_000)
      get arena_buy_and_hold_path

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("A few stocks make a large part of the gain")
    end
  end

  it "is in French too, with its figures" do
    get "/fr/alpha-arena/buy-and-hold"

    expect(response.parsed_body.at_css(".page-lead").text)
      .to eq("Sur 4 actions américaines en dix ans, 2 stratégies connues ont rapporté plus qu'acheter et conserver dans " \
             "25\u00a0% des 8 tests.")
  end

  it "gives every result in a file, strategies in the pages' order", :aggregate_failures do
    get "/alpha-arena/buy-and-hold.csv"

    lines = CSV.parse(response.body, headers: true)
    expect(lines.map { |line| line.values_at("strategy", "symbol") })
      .to eq(["Golden cross", "Breakout"].product(%w[KO MCD NVDA PEP]))
    expect(lines.first.to_h).to include("final_amount" => "90000.0", "holding_final_amount" => "80000.0",
                                        "days_invested_pct" => "60.0", "worst_drop_pct" => "-20.0")
  end

  it "waits for the first results", :aggregate_failures do
    Arena::StockResult.delete_all

    get arena_buy_and_hold_path
    expect(response).to redirect_to(arena_examples_path)
    get "/alpha-arena/buy-and-hold.csv"
    expect(response).to have_http_status(:not_found)
  end
end
