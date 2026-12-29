# frozen_string_literal: true

require "rails_helper"

RSpec.describe Screeners::ReadyScreenPage do
  let(:screen) { Screeners::ReadyScreen.find("oversold-stocks") }

  def page_with(count, **)
    found = create_list(:stock, count).map do |stock|
      Screeners::ReadyScreensService::Match.new(symbol: stock.symbol, name: stock.name, value: 25.0)
    end
    result = Screeners::ReadyScreensService::Result.new(session_date: Date.new(2026, 12, 18),
                                                        matches: { "oversold-stocks" => found })
    described_class.build(screen: screen, result: result, **)
  end

  it "keeps every match without a limit" do
    expect(page_with(6)).to have_attributes(total: 6, cut_short?: false, matches: have_attributes(size: 6))
  end

  it "keeps the total of a list it cuts" do
    expect(page_with(6, limit: 5)).to have_attributes(total: 6, cut_short?: true, matches: have_attributes(size: 5))
  end

  it "is whole at exactly the limit" do
    expect(page_with(5, limit: 5)).to have_attributes(total: 5, cut_short?: false)
  end

  it "follows the market, unless asked for the closes behind the matches" do
    expect([page_with(1), page_with(1, live: false)].map { it.list.symbols.size }).to eq([1, 0])
  end

  it "is due for new prices as soon as either of its lists is" do
    dues = [[30, 300], [600, 60], [nil, 60], [nil, nil]].map do |known, joining|
      page = page_with(1)
      allow(page.list).to receive(:next_update).and_return(known)
      allow(page.new_matches).to receive(:next_update).and_return(joining)
      page.next_update
    end

    expect(dues).to eq([30, 60, 60, nil])
  end

  it "counts the matches of every choice" do
    expect(page_with(2, limit: 1).choices.transform_keys(&:key)).to eq(oversold: 2, overbought: 0, above_average: 0, below_average: 0)
  end

  it "says how trading on its condition went, once the tests have run", :aggregate_failures do
    expect(page_with(0)).to have_attributes(study: nil, tested_example: nil)

    store_screen_studies("rsi_30_70" => 1, "200_day_average" => 3)
    create(:arena_backtest, :example, example_key: "rsi_30_70", example_symbol: "AAPL")
    page = page_with(0)

    expect(page.study).to have_attributes(stocks: 4, beat_pct: 25.0, verdict: :sometimes)
    expect(page.tested_example.path_params).to eq(slug: "rsi-30-70", asset: "aapl")
  end

  describe "the card of the screener's front page" do
    def result_with(counts)
      stock = create(:stock)
      match = Screeners::ReadyScreensService::Match.new(symbol: stock.symbol, name: stock.name, value: 25.0)
      Screeners::ReadyScreensService::Result.new(session_date: Date.new(2026, 12, 18), near: { "oversold-stocks" => [stock.symbol] },
                                                 matches: counts.transform_values { |count| [match] * count })
    end

    def preview(counts, screen = nil)
      allow(Screeners::ReadyScreensService).to receive(:call).and_return(result_with(counts))
      described_class.preview(screen)
    end

    it "opens on a condition that stocks meet, or on the one asked for", :aggregate_failures do
      expect(preview({ "overbought-stocks" => 7 })).to have_attributes(key: :overbought, total: 7, cut_short?: true)
      expect(preview({ "overbought-stocks" => 7 }, screen)).to have_attributes(key: :oversold, total: 0, cut_short?: false)
      expect(preview({})).to have_attributes(key: :oversold)
    end

    it "asks for the prices of the matches it shows alone", :aggregate_failures do
      expect(preview({ "oversold-stocks" => 1 }, screen).stale_symbols).to eq([Asset.last.symbol])
      expect(preview({}, screen).stale_symbols).to eq([])
      expect(described_class.build(screen: screen, result: result_with({})).stale_symbols).to eq([Asset.last.symbol])
    end
  end
end
