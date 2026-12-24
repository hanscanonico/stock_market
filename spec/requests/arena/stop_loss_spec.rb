# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena stop-loss tests" do
  def store(key, symbol, without:, with:, drop: -30)
    create(:arena_exit_limit_result, example_key: key, example_symbol: symbol, final_value: without, max_drawdown_pct: drop)
    store_limits(:stop_loss, key, symbol, with, drop: drop)
  end

  def store_limits(kind, key, symbol, results, drop: -30)
    Arena::ExitLimitResult::LEVELS.fetch(kind).zip(results) do |level, (value, level_drop)|
      create(:arena_exit_limit_result, example_key: key, example_symbol: symbol, final_value: value,
                                       max_drawdown_pct: level_drop || drop, **{ kind => level })
    end
  end

  def table_rows(index)
    response.parsed_body.css("table")[index].css("tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  end

  before do
    tests = [%w[golden_cross SPY], %w[golden_cross AAPL], %w[breakout SPY], %w[breakout AAPL]]
    allow(Arena::ExitLimitResult).to receive(:examples).and_return(tests.map { |test| Arena::Example.find(*test) })
    store("golden_cross", "SPY", without: 200_000, with: [[150_000, -20], [160_000, -25], 200_000])
    store("golden_cross", "AAPL", without: 100_000, with: [90_000, [130_000, -35], 100_000.4])
    store("breakout", "SPY", without: 100_000, with: [100_000, 60_000, 100_000])
  end

  it "counts what each stop-loss did to the same tests", :aggregate_failures do
    get arena_stop_loss_path

    expect(response.parsed_body.at_css(".arena-lead").text.squish)
      .to eq("In 3 backtests, a 10% stop-loss left more money in 1, changed nothing in 0 and left less in 2.")
    expect(response.parsed_body.at_css(".arena-lead + p").text).to include("from Dec 21, 2016 to Dec 21, 2026")
    expect(table_rows(0)).to eq([["5%", "0", "1", "2", "1", "0", "-17.50%"],
                                 ["10%", "1", "0", "2", "1", "1", "-20.00%"],
                                 ["20%", "0", "3", "0", "0", "0", "—"]])
    expect(response.body).not_to include('content="noindex')
  end

  it "counts a worst drop smaller or larger by a hundredth of a percent" do
    { "SPY" => -29.99, "AAPL" => -30.01 }.each do |symbol, drop|
      Arena::ExitLimitResult.where(example_key: "golden_cross", example_symbol: symbol, stop_loss: 20).update_all(max_drawdown_pct: drop)
    end
    get arena_stop_loss_path

    expect(table_rows(0).last).to eq(["20%", "0", "3", "0", "1", "1", "—"])
  end

  it "shows each test with and without the 10% one, and a gap where none is stored", :aggregate_failures do
    get arena_stop_loss_path

    expect(table_rows(1)).to eq([["S&P 500 (SPY)", "$160,000 vs $200,000", "$60,000 vs $100,000"],
                                 ["Apple", "$130,000 vs $100,000", "—"]])
    expect(response.parsed_body.css("table")[1].css("thead th").map { |cell| cell.text.squish }).to eq(["Asset", "Golden cross", "Breakout"])
    expect(response.parsed_body.css("table td .text-success").map(&:text)).to eq(["$130,000"])
    expect(response.parsed_body.css("table td .text-error").map(&:text)).to eq(["$160,000", "$60,000"])
  end

  it "leaves out tests of a removed strategy or asset, and those too old to compare", :aggregate_failures do
    store("golden_cross", "KO", without: 100_000, with: [1, 1, 1])
    get arena_stop_loss_path
    expect(response.body).to include("In 3 backtests")

    Arena::ExitLimitResult.where(example_key: "breakout").update_all(data_through: Date.new(2026, 12, 1))
    get arena_stop_loss_path
    expect(response).to redirect_to(arena_examples_path)
  end

  it "stays while a longer list of assets waits for its tests" do
    stub_const("Arena::StudyResult::PLENTY", 3)
    allow(Arena::ExitLimitResult).to receive(:examples).and_return(Arena::Example.all.select(&:symbol))
    get arena_stop_loss_path

    expect(response).to have_http_status(:ok)
  end

  context "with the same tests run with a trailing stop" do
    before do
      store_limits(:trailing_stop, "golden_cross", "SPY", [100_000, [50_000, -20], 200_000])
      store_limits(:trailing_stop, "golden_cross", "AAPL", [90_000, 110_000, 100_000])
    end

    it "says nothing until most of them are stored" do
      get arena_stop_loss_path

      expect(response.body).not_to match(/Do trailing stops work better|trailing stop is tested|trailing stop in 31/)
    end

    it "counts what they did apart, and names the tests they changed the most", :aggregate_failures do
      store_limits(:trailing_stop, "breakout", "SPY", [100_000, 100_000, 100_000])
      get arena_stop_loss_path

      expect(response.parsed_body.at_css(".arena-lead").text).to include("a 10% stop-loss left more money in 1")
      section = response.parsed_body.at_css("#trailing-stop + .arena-notes")
      expect(section.text.squish)
        .to include("In 3 backtests, a 10% trailing stop left more money in 1, changed nothing in 1 and left less in 1. " \
                    "The worst drop was smaller in 1. The costliest case was Golden cross on the S&P 500 (SPY): $50,000 at " \
                    "the end, against $200,000 without the trailing stop. The best was Golden cross on Apple: $110,000, " \
                    "against $100,000 without it.")
      expect(section.css("a").pluck("href")).to eq(%w[spy aapl].map { |asset| "/alpha-arena/examples/golden-cross/#{asset}" })
      expect(table_rows(2)).to eq([["5%", "0", "1", "2", "0", "0", "-30.00%"],
                                   ["10%", "1", "1", "1", "1", "0", "-32.50%"],
                                   ["20%", "0", "3", "0", "0", "0", "—"]])
    end
  end

  it "leads to a form filled with a stop-loss" do
    get arena_stop_loss_path
    get response.parsed_body.at_css(".arena-offer a.btn")["href"]

    expect(response.parsed_body.at_css("#config_stop_loss")["value"]).to eq("10")
    expect(response.parsed_body.at_css("select[name='config[buy][0][indicator_kind]'] option[selected]")["value"]).to eq("sma")
  end

  it "answers in French, and is linked from the tests" do
    get "/fr/alpha-arena/stop-loss"
    expect(response.parsed_body.at_css("h1").text).to eq("Le stop-loss est-il efficace\u00a0?")

    get "/fr/alpha-arena/examples"
    expect(response.parsed_body.css("a[href='/fr/alpha-arena/stop-loss']")).to be_present
  end

  it "waits for most of the tests, and is linked and listed only then", :aggregate_failures do
    Arena::ExitLimitResult.where(stop_loss: 20, example_symbol: "AAPL").delete_all
    get arena_stop_loss_path
    expect(response).to redirect_to(arena_examples_path)

    get arena_examples_path
    expect(response.parsed_body.css("a[href='#{arena_stop_loss_path}']")).to be_empty
    expect(Sitemaps::DocumentService.call(fresh: true)).not_to include("alpha-arena/stop-loss")
  end
end
