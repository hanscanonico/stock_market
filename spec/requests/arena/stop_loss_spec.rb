# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena stop-loss tests" do
  def store(key, symbol, without:, with:, drop: -30)
    create(:arena_stop_loss_result, example_key: key, example_symbol: symbol, final_value: without, max_drawdown_pct: drop)
    Arena::StopLossResult::LEVELS.zip(with) do |level, (value, level_drop)|
      create(:arena_stop_loss_result, example_key: key, example_symbol: symbol, stop_loss: level, final_value: value,
                                      max_drawdown_pct: level_drop || drop)
    end
  end

  def table_rows(index)
    response.parsed_body.css("table")[index].css("tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  end

  before do
    store("golden_cross", "SPY", without: 200_000, with: [[150_000, -20], [160_000, -25], 200_000])
    store("golden_cross", "AAPL", without: 100_000, with: [90_000, 130_000, 100_000.4])
    store("breakout", "SPY", without: 100_000, with: [100_000, 60_000, 100_000])
  end

  it "counts what each stop-loss did to the same tests", :aggregate_failures do
    get arena_stop_loss_path

    expect(response.parsed_body.at_css(".arena-lead").text.squish)
      .to eq("In 3 backtests, a 10% stop-loss left more money in 1, changed nothing in 0 and left less in 2.")
    expect(table_rows(0)).to eq([["5%", "0", "1", "2", "1", "-17.50%"],
                                 ["10%", "1", "0", "2", "1", "-20.00%"],
                                 ["20%", "0", "3", "0", "0", "—"]])
    expect(response.body).not_to include('content="noindex')
  end

  it "shows each test with and without the 10% one, and a gap where none is stored" do
    get arena_stop_loss_path

    expect(table_rows(1)).to eq([["Golden cross", "$160,000 vs $200,000", "$130,000 vs $100,000"],
                                 ["Breakout", "$60,000 vs $100,000", "—"]])
  end

  it "leads to a form filled with a stop-loss" do
    get arena_stop_loss_path
    get response.parsed_body.at_css(".arena-offer a.btn")["href"]

    expect(response.parsed_body.at_css("#config_stop_loss")["value"]).to eq("10")
    expect(response.parsed_body.at_css("select[name='config[buy][0][indicator_kind]'] option[selected]")["value"]).to eq("sma")
  end

  it "answers in French, and is linked from the tests" do
    get "/fr/alpha-arena/stop-loss"
    expect(response.parsed_body.at_css("h1").text).to eq("Le stop-loss est-il efficace ?")

    get "/fr/alpha-arena/examples"
    expect(response.parsed_body.css("a[href='/fr/alpha-arena/stop-loss']")).to be_present
  end

  it "leaves out a test without all its results, and sends to the tests until one is complete" do
    Arena::StopLossResult.where(stop_loss: 20).where.not(example_symbol: "AAPL").delete_all
    get arena_stop_loss_path
    expect(response.body).to include("In 1 backtests")

    Arena::StopLossResult.where(stop_loss: 20).delete_all
    get arena_stop_loss_path
    expect(response).to redirect_to(arena_examples_path)
  end
end
