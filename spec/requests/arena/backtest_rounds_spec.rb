# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena backtest round" do
  let(:backtest) { create(:arena_backtest, :succeeded) }
  let(:trade) do
    { "executed_on" => "2025-03-04", "side" => "sell", "symbol" => "NVDA", "shares" => "1234.5", "price" => "50.25", "fee" => "12.4",
      "cash_delta" => "-62000.4" }
  end

  before do
    backtest.rounds.create!(position: 1, started_on: Date.new(2025, 3, 3), ends_on: Date.new(2025, 3, 7), status: "settled",
                            starting_cash: 100_000, final_value: 103_250.5, return_pct: 3.2505, fees_paid: 24.8,
                            trades_count: 1, trades: [trade])
  end

  def texts(css) = response.parsed_body.css(css).map { |node| node.text.squish }

  { "en" => [["$100,000.00", "$103,250.50", "+3.25%", "$24.80"], ["1,234.5", "50.25", "$12.40", "-$62,000.40"]],
    "fr" => [["100 000,00 $", "103 250,50 $", "+3,25 %", "24,80 $"], ["1 234,5", "50,25", "12,40 $", "-62 000,40 $"]] }
    .each do |language, (summary, row)|
    it "shows its figures and trades (#{language})", :aggregate_failures do
      get arena_backtest_round_path(backtest, 1), headers: { "Accept-Language" => language }

      expect(texts(".arena-stat-value")).to eq(summary)
      expect(texts("tbody td").last(4)).to eq(row)
    end
  end

  it "comes back to its list from the pages of its trades and of the test's rounds", :aggregate_failures do
    stub_const("Arena::BacktestRoundPage::TRADES_PER_PAGE", 1)
    stub_const("Arena::BacktestPage::ROUNDS_PER_PAGE", 1)
    round = backtest.rounds.first
    round.update!(trades: [trade, trade])
    backtest.rounds.create!(round.attributes.except("id").merge("position" => 2))

    { arena_backtest_round_path(backtest, 1) => "trades", arena_backtest_path(backtest) => "rounds" }.each do |path, list|
      get path

      expect(response.parsed_body.css(".pager a[rel=next]").pluck("href").uniq).to eq(["#{path}?page=2##{list}"])
      expect(response.parsed_body.at_css("##{list}").text).to be_present
    end
  end

  it "dates a round that was still open to the last day of its test, with or without a planned end", :aggregate_failures do
    [Date.new(2025, 4, 6), nil].each.with_index(2) do |planned_end, position|
      backtest.rounds.create!(position: position, started_on: Date.new(2025, 3, 24), ends_on: planned_end, status: "open",
                              starting_cash: 100_000, fees_paid: 0, trades_count: 0, trades: [])

      get arena_backtest_round_path(backtest, position)

      expect(texts("h1 + p")).to eq(["Mar 24 to Mar 28, 2025 Open"])
    end
  end

  it "writes the first of a month as French does" do
    backtest.rounds.first.update!(trades: [trade.merge("executed_on" => "2025-04-01")])

    get arena_backtest_round_path(backtest, 1), headers: { "Accept-Language" => "fr" }

    expect(texts("tbody td").first).to eq("1er avril 2025")
  end
end
