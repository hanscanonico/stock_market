# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena profit target tests" do
  def store(key, symbol, without:, with:)
    [nil, 10, 20, 50].zip([without, *with]) do |target, (value, drop)|
      create(:arena_exit_limit_result, example_key: key, example_symbol: symbol, take_profit: target, final_value: value,
                                       max_drawdown_pct: drop || -30)
    end
  end

  def store_stops
    levels = Arena::ExitLimitResult::LEVELS.fetch(:stop_loss)
    [%w[golden_cross SPY], %w[golden_cross AAPL], %w[breakout SPY]].product(levels).each do |(key, symbol), level|
      create(:arena_exit_limit_result, example_key: key, example_symbol: symbol, stop_loss: level)
    end
  end

  def table_rows(index)
    response.parsed_body.css("table")[index].css("tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  end

  before do
    tests = [%w[golden_cross SPY], %w[golden_cross AAPL], %w[breakout SPY]]
    allow(Arena::ExitLimitResult).to receive(:examples).and_return(tests.map { |test| Arena::Example.find(*test) })
    store("golden_cross", "SPY", without: 200_000, with: [[90_000, -20], [100_000, -25], 200_000])
    store("golden_cross", "AAPL", without: 100_000, with: [90_000, 130_000, 100_000])
    store("breakout", "SPY", without: 100_000, with: [100_000, 100_000, 100_000])
  end

  it "opens with what a 20% target did, and compares the three", :aggregate_failures do
    get arena_take_profit_path

    answer = "In 3 backtests, selling at a 20% gain left more money in 1, changed nothing in 1 and left less in 1."
    expect(response.parsed_body.at_css(".arena-lead").text.squish).to eq(answer)
    expect(response.parsed_body.at_css("meta[name=description]")["content"]).to eq(answer)
    expect(response.parsed_body.at_css("thead th").text).to eq("Profit target")
    expect(table_rows(0)).to eq([["10%", "0", "1", "2", "1", "0", "-32.50%"], ["20%", "1", "1", "1", "1", "0", "-10.00%"],
                                 ["50%", "0", "3", "0", "0", "0", "—"]])
    expect(response.body).not_to include('content="noindex')
  end

  it "names the tests it changed the most, and shows each one with and without it", :aggregate_failures do
    get arena_take_profit_path

    expect(response.parsed_body.css("p").map { |paragraph| paragraph.text.squish })
      .to include("The costliest case was Golden cross on the S&P 500 (SPY): $100,000 at the end, against $200,000 without the " \
                  "target. The best was Golden cross on Apple: $130,000, against $100,000 without it.",
                  a_string_ending_with("At 20%, the worst drop was smaller in 1 of the 3 tests."))
    expect(table_rows(1)).to eq([["S&P 500 (SPY)", "$100,000 vs $200,000", "$100,000 no change"],
                                 ["Apple", "$130,000 vs $100,000", "—"]])
  end

  it "leads to a form filled with a target, for a strategy that keeps its own exit", :aggregate_failures do
    get arena_take_profit_path
    get response.parsed_body.at_css(".arena-offer a.btn")["href"]

    expect(response.parsed_body.at_css("#config_take_profit")["value"]).to eq("20")
    expect(response.parsed_body.at_css("select[name='config[sell][0][indicator_kind]'] option[selected]")).to be_present
  end

  it "gives its own file, without the stops", :aggregate_failures do
    store_stops
    get "/alpha-arena/take-profit.csv"

    lines = CSV.parse(response.body, headers: true)
    expect(lines.headers).to eq(%w[strategy symbol take_profit_pct worst_drop_pct from to start_amount final_amount])
    expect(lines.pluck("take_profit_pct").tally).to eq(nil => 3, "10" => 3, "20" => 3, "50" => 3)

    get "/alpha-arena/stop-loss.csv"
    expect(CSV.parse(response.body, headers: true).pluck("stop_loss_pct").tally).to eq(nil => 3, "5" => 3, "10" => 3, "20" => 3)
  end

  it "is in French too, with its figures" do
    get "/fr/alpha-arena/take-profit"

    expect(response.parsed_body.at_css(".arena-lead").text)
      .to eq("Sur 3 tests, vendre dès 20\u00a0% de gain a laissé plus d'argent dans 1 cas, n'a rien changé dans 1 et en a " \
             "laissé moins dans 1.")
  end

  it "keeps the file back with the page while the first run has too few tests", :aggregate_failures do
    allow(Arena::ExitLimitResult).to receive(:examples).and_return(Arena::Example.all.select(&:symbol))

    get arena_take_profit_path
    expect(response).to redirect_to(arena_examples_path)
    get "/alpha-arena/take-profit.csv"
    expect(response).to have_http_status(:not_found)
  end

  it "waits for its own tests, without holding back the stop-losses", :aggregate_failures do
    Arena::ExitLimitResult.where.not(take_profit: nil).delete_all
    store_stops

    get arena_take_profit_path
    expect(response).to redirect_to(arena_examples_path)
    get "/alpha-arena/take-profit.csv"
    expect(response).to have_http_status(:not_found)
    get arena_stop_loss_path
    expect(response).to have_http_status(:ok)
  end
end
