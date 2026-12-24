# frozen_string_literal: true

require "rails_helper"

RSpec.describe Screeners::ReadyScreensService do
  let(:session_date) { Date.new(2026, 12, 18) }

  # Every close moves by +step+ except each +against+th one, which moves the other way.
  def stock_drifting(symbol, step:, against: 100, last_date: session_date, **attributes)
    dates = Array.new(60) { |i| last_date - (59 - i) }
    create(:stock, symbol: symbol, **attributes).tap do |stock|
      close = 100.0
      seed_asset_values(stock, dates) { |_date, i| { close: close += ((i + 1) % against).zero? ? -step : step } }
    end
  end

  def symbols(slug) = described_class.call.matches.fetch(slug).map(&:symbol)

  it "splits the stocks past each threshold, the furthest first", :aggregate_failures do
    stock_drifting("FALL5", step: -1.0, against: 5)
    stock_drifting("FALL9", step: -1.0, against: 9)
    stock_drifting("RISE5", step: 1.0, against: 5)
    stock_drifting("RISE9", step: 1.0, against: 9)
    stock_drifting("CALM", step: 1.0, against: 2)

    expect(symbols("oversold-stocks")).to eq(%w[FALL9 FALL5])
    expect(symbols("overbought-stocks")).to eq(%w[RISE9 RISE5])
  end

  it "names the stocks that could come to match, the nearest to the threshold first", :aggregate_failures do
    { "FALL9" => 9, "FALL4" => 4, "FALL3" => 3, "CALM" => 2 }.each { |symbol, against| stock_drifting(symbol, step: -1.0, against: against) }

    expect(described_class.call.near).to eq("oversold-stocks" => %w[FALL3 CALM], "overbought-stocks" => %w[CALM FALL3 FALL4 FALL9])
    stub_const("Screeners::ReadyScreensService::NEAR", 1)
    expect(described_class.call.near).to eq("oversold-stocks" => %w[FALL3], "overbought-stocks" => %w[CALM])
  end

  it "gives the value the chart's indicator has over a longer history" do
    dates = Array.new(300) { |i| session_date - (299 - i) }
    stock = create(:stock, symbol: "TURNED")
    close = 100.0
    seed_asset_values(stock, dates) { |_date, i| { close: close += i < 250 || (i % 5).zero? ? 1.0 : -1.0 } }
    rsi = Indicators::SeriesResolverService.call(asset_values: stock.asset_values.chronological.to_a, kind: "rsi",
                                                 period: 14, params: {}, output: "value").last

    expect(described_class.call.matches["oversold-stocks"].sole)
      .to have_attributes(symbol: "TURNED", value: be_within(0.01).of(rsi))
  end

  it "leaves out stocks missing from the session" do
    stock_drifting("FALL5", step: -1.0, against: 5)
    stock_drifting("FALL6", step: -1.0, against: 6)
    stock_drifting("HALTED", step: -1.0, last_date: session_date - 3)

    expect(symbols("oversold-stocks")).not_to include("HALTED")
  end

  it "reads the bars once per finished sync", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    stock_drifting("FALL5", step: -1.0, against: 5)
    create(:asset_sync_run, category: "stock", status: :completed, finished_at: 1.hour.ago)
    described_class.call
    stock_drifting("FALL9", step: -1.0, against: 9)

    expect(symbols("oversold-stocks")).to eq(%w[FALL5])
    create(:asset_sync_run, category: "stock", status: :completed, finished_at: Time.current)
    expect(symbols("oversold-stocks")).to eq(%w[FALL9 FALL5])
  end

  it "has no matches before the first prices" do
    expect(described_class.call).to have_attributes(session_date: nil, matches: {})
  end

  it_behaves_like "a list left uncached during a stock sync"
end
