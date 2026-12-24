# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::AlertExamplesService do
  let(:session_date) { Date.new(2026, 12, 18) }

  # Closes that go up and down by one, then make +last_moves+.
  def stock_ending_with(symbol, *last_moves, last_date: session_date)
    moves = Array.new(60 - last_moves.size) { |i| i.even? ? 1.0 : -1.0 } + last_moves
    dates = Array.new(60) { |i| last_date - (59 - i) }
    close = 100.0
    seed_asset_values(create(:stock, symbol: symbol), dates) { |_date, i| { close: close += moves[i] } }
  end

  def symbols(key) = described_class.call.matches.fetch(key).map(&:symbol)

  it "lists the stocks each alert would have fired for at the last close", :aggregate_failures do
    stock_ending_with("DROP", -15.0)
    stock_ending_with("JUMP", -1.0, 15.0)
    stock_ending_with("CALM")

    expect(symbols(:rsi_oversold)).to eq(%w[DROP])
    expect(symbols(:rsi_overbought)).to eq(%w[JUMP])
    expect(symbols(:above_upper_band)).to eq(%w[JUMP])
    expect(symbols(:macd_above_signal)).to include("JUMP")
    expect(symbols(:macd_above_signal)).not_to include("DROP")
  end

  it "leaves out a stock that was already past the level the day before" do
    stock_ending_with("DROP", -15.0)
    stock_ending_with("STAYED", -15.0, -1.0)

    expect(symbols(:rsi_oversold)).to eq(%w[DROP])
  end

  it "lists the stocks from A to Z, without those missing from the session" do
    %w[FELL DROP].each { |symbol| stock_ending_with(symbol, -15.0) }
    stock_ending_with("HALTED", -15.0, last_date: session_date - 3)

    expect(symbols(:rsi_oversold)).to eq(%w[DROP FELL])
  end

  it "only shows alerts that a user can create" do
    asset = create(:stock)

    Indicators::AlertExample::ALL.each do |example|
      expect(build(:indicator_alert, asset: asset, threshold: nil, **example.params)).to be_valid, example.key.to_s
    end
  end

  it "reads the bars once per finished sync", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    stock_ending_with("DROP", -15.0)
    create(:asset_sync_run, :completed, category: "stock", finished_at: 1.hour.ago)
    described_class.call
    stock_ending_with("FELL", -15.0)

    expect(symbols(:rsi_oversold)).to eq(%w[DROP])
    create(:asset_sync_run, :completed, category: "stock", finished_at: Time.current)
    expect(symbols(:rsi_oversold)).to eq(%w[DROP FELL])
  end

  it "has no matches before the first prices" do
    expect(described_class.call).to have_attributes(session_date: nil, matches: {})
  end

  it_behaves_like "a list left uncached during a stock sync"
end
