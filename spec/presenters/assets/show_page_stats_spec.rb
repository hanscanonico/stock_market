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

  # The two ends of the chart, then what changed between them.
  def figures(page)
    { ends: page.first_and_last_bars.values_at(0, -1).compact.map { |bar| [bar.date.day, bar.close] }, stats: page.price_stats }
  end

  describe "the figures of the chart's caption" do
    it "are those of the first and last bars of the window" do
      expect(figures(build(start_date: "2026-03-02", end_date: "2026-03-05"))).to match(
        ends: [[2, 102.5], [5, 105.5]],
        stats: { first_price: 102.5, last_price: 105.5, price_change: 3, points: 3,
                 percent_change: a_value_within(1e-9).of(3 / 102.5 * 100) }
      )
    end

    it "are none in an empty window" do
      expect(figures(build(start_date: "2027-01-01"))).to eq(ends: [], stats: nil)
    end

    it "have no change with one bar" do
      expect(figures(build(start_date: "2026-03-04", end_date: "2026-03-04"))).to eq(ends: [[4, 104.5], [4, 104.5]], stats: nil)
    end

    it "are converted with the chart" do
      fx_pair = create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
      (1..6).each { |i| create(:stock_value, asset: fx_pair, date: Date.new(2026, 3, i), open: 2, high: 2, low: 2, close: 2) }

      expect(figures(build(display_currency: "EUR"))).to match(
        ends: [[1, 50.75], [6, 53.25]], stats: a_hash_including(first_price: 50.75, last_price: 53.25)
      )
    end

    it "are those of the asset alone where the one it is compared with has no price" do
      other = create(:stock, symbol: "MSFT", currency: "USD")
      (2..3).each { |i| create(:stock_value, asset: other, date: Date.new(2026, 3, i), close: 300.0) }
      page = build(compare_with: "MSFT", start_date: "2026-03-05")

      expect(page).not_to be_compared
      expect(figures(page)[:ends]).to eq([[5, 105.5], [6, 106.5]])
    end
  end
end
