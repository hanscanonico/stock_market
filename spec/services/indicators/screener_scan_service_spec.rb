# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::ScreenerScanService do
  let(:criteria) do
    ScreenerCriteria.new(
      indicator_kind: "rsi",
      period: 14,
      output: "value",
      comparator: "is_above",
      threshold: 50
    )
  end

  let!(:stock_a) { create(:stock) }
  let!(:stock_b) { create(:stock) }
  let!(:stock_c) { create(:stock) }

  before do
    # stock_a: RSI will be high (prices trending up strongly)
    20.times do |i|
      create(:stock_value, asset: stock_a, date: (25 - i).days.ago, close: 100.0 + (i * 2.0))
    end

    # stock_b: RSI will be low (prices trending down)
    20.times do |i|
      create(:stock_value, asset: stock_b, date: (25 - i).days.ago, close: 200.0 - (i * 2.0))
    end

    # stock_c: only 1 row — should be skipped
    create(:stock_value, asset: stock_c, date: 1.day.ago)
  end

  describe ".call" do
    subject(:results) do
      described_class.call(criteria: criteria, asset_scope: Asset.where(id: [stock_a.id, stock_b.id, stock_c.id]))
    end

    it "returns only assets whose series meets the condition" do
      returned_ids = results.map { |r| r[:asset].id }
      expect(returned_ids).to include(stock_a.id)
      expect(returned_ids).not_to include(stock_b.id)
    end

    it "skips assets with fewer than 2 rows" do
      returned_ids = results.map { |r| r[:asset].id }
      expect(returned_ids).not_to include(stock_c.id)
    end

    it "includes the matched indicator value" do
      match = results.find { |r| r[:asset].id == stock_a.id }
      expect(match[:value]).to be_a(Numeric)
    end

    it "returns an array" do
      expect(results).to be_an(Array)
    end
  end
end
