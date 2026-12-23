# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::StockSplitsService do
  include ActiveSupport::Testing::TimeHelpers

  let(:session_date) { Date.new(2026, 12, 18) }

  before { travel_to(Date.new(2026, 12, 19)) }

  # bars: { date => [close, ratio] }
  def stock(symbol, bars, price: 100, last_date: session_date, **)
    create(:stock, symbol: symbol, **).tap do |stock|
      bars.each { |date, (close, ratio)| create(:stock_value, asset: stock, date: date, close: close, stock_splits: ratio || 0) }
      stock.update!(current_price: price, current_price_date: last_date)
    end
  end

  def events = described_class.call.events

  it "lists each split with the change since the close before it" do
    stock("NVDA", { "2024-06-07" => [80], "2024-06-10" => [82, 10] })
    stock("DD", { "2026-06-23" => [125], "2026-06-24" => [120, 0.3333] })

    expect(events).to match(
      [have_attributes(symbol: "DD", date: Date.new(2026, 6, 24), split: have_attributes(old_shares: 3), change_percent: -20),
       have_attributes(symbol: "NVDA", date: Date.new(2024, 6, 10), split: have_attributes(new_shares: 10), change_percent: 25)]
    )
  end

  it "gives no change while the closes before the split are not rescaled" do
    stock("KLAC", { "2026-06-11" => [2405], "2026-06-12" => [253, 10] })

    expect(events).to contain_exactly(have_attributes(symbol: "KLAC", change_percent: nil))
  end

  it "shows a split filed under two dates once, on the later one", :aggregate_failures do
    stock("CVNA", { "2026-05-07" => [80, 5], "2026-05-08" => [80, 5] })
    stock("NVDA", { "2024-06-10" => [80, 10], "2026-06-10" => [80, 10] })

    expect(events.map { |event| [event.symbol, event.date.iso8601] })
      .to eq([%w[NVDA 2026-06-10], %w[CVNA 2026-05-08], %w[NVDA 2024-06-10]])
  end

  it "covers this year and the two before" do
    stock("OLD", { "2023-12-28" => [80], "2023-12-29" => [80, 2] })
    stock("KEPT", { "2024-01-02" => [80, 2] })

    expect(events).to contain_exactly(have_attributes(symbol: "KEPT", change_percent: nil))
  end

  it "leaves out spin-offs, and stocks it cannot price at the session" do
    split = { "2026-05-07" => [80], "2026-05-08" => [80, 5] }
    stock("GE", { "2024-04-01" => [80], "2024-04-02" => [80, 1.253] })
    stock("HALTED", split, last_date: session_date - 3)
    stock("PENNY", split, price: 0.9)
    stock("MC.PA", split, currency: "EUR")
    stock("CVNA", split)

    expect(events.map(&:symbol)).to eq(%w[CVNA])
  end

  it "reads the splits once per finished sync", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    stock("CVNA", { "2026-05-08" => [80, 5] })
    create(:asset_sync_run, category: "stock", status: :completed, finished_at: 1.hour.ago)
    described_class.call
    stock("MNST", { "2026-08-11" => [80, 2] })

    expect(events.map(&:symbol)).to eq(%w[CVNA])
    create(:asset_sync_run, category: "stock", status: :completed, finished_at: Time.current)
    expect(events.map(&:symbol)).to eq(%w[MNST CVNA])
  end

  it "has no splits before the first prices" do
    expect(described_class.call).to have_attributes(session_date: nil, events: [])
  end

  it_behaves_like "a list left uncached during a stock sync"
end
