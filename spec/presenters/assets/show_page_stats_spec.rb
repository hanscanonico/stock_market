# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::ShowPage do
  let(:stock) { create(:stock, symbol: "AAPL", currency: "USD") }
  let!(:bars) do
    (1..6).map do |i|
      create(:stock_value, asset: stock, date: Date.new(2026, 3, i), open: 100.0 + i, high: 110.0 + i,
                           low: 90.0 + i, close: 100.5 + i, volume: 1_000 * i)
    end
  end

  def build(**params)
    window_params = ActionController::Parameters.new({ symbol: stock.symbol }.merge(params)).permit!
    described_class.build(window: Assets::ChartWindow.resolve(params: window_params))
  end

  def grid(page)
    latest = page.latest_bar
    { count: page.data_points_count, stats: page.price_stats,
      latest: latest && [latest.date, latest.open, latest.high, latest.low, latest.close, latest.volume] }
  end

  describe "the figures of the stats grid" do
    it "reads the first and last bars of the window" do
      expect(grid(build(start_date: "2026-03-02", end_date: "2026-03-05"))).to match(
        count: 4,
        latest: [Date.new(2026, 3, 5), 105, 115, 95, 105.5, 5_000],
        stats: { first_price: 102.5, last_price: 105.5, price_change: 3,
                 percent_change: a_value_within(1e-9).of(3 / 102.5 * 100) }
      )
    end

    context "with an empty window" do
      it "has no bar and no statistics" do
        expect(grid(build(start_date: "2027-01-01"))).to eq(count: 0, latest: nil, stats: nil)
      end
    end

    context "with a one-bar window" do
      it "shows the bar without statistics" do
        expect(grid(build(start_date: "2026-03-04", end_date: "2026-03-04"))).to eq(
          count: 1, latest: [Date.new(2026, 3, 4), 104, 114, 94, 104.5, 4_000], stats: nil
        )
      end
    end

    context "in another currency" do
      before do
        fx_pair = create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
        (1..6).each do |i|
          create(:stock_value, asset: fx_pair, date: Date.new(2026, 3, i), open: 2, high: 2, low: 2, close: 2)
        end
      end

      it "converts the bars it shows" do
        page = build(display_currency: "EUR")

        expect(grid(page)).to include(count: 6, latest: [Date.new(2026, 3, 6), 53, 58, 48, 53.25, 6_000])
        expect(page.price_stats).to include(first_price: 50.75, last_price: 53.25)
      end
    end

    context "with a comparison" do
      before do
        other = create(:stock, symbol: "MSFT", currency: "USD")
        (2..3).each { |i| create(:stock_value, asset: other, date: Date.new(2026, 3, i), close: 300.0) }
      end

      it "keeps the figures of the main asset" do
        expect(grid(build(compare_with: "MSFT"))).to include(
          count: 6, latest: [Date.new(2026, 3, 6), 106, 116, 96, 106.5, 6_000]
        )
      end

      it "has no statistics for a one-bar window" do
        expect(grid(build(compare_with: "MSFT", start_date: "2026-03-02", end_date: "2026-03-02"))).to eq(
          count: 1, latest: [Date.new(2026, 3, 2), 102, 112, 92, 102.5, 2_000], stats: nil
        )
      end
    end
  end
end
