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

    context "with a compare series that needs more history than the subject" do
      let(:criteria) do
        ScreenerCriteria.new(indicator_kind: "sma", period: 20, output: "value", comparator: "is_above",
                             compare_kind: "sma", compare_period: 200, compare_output: "value")
      end
      let!(:long_history) { create(:stock) }

      before do
        210.times { |i| create(:stock_value, asset: long_history, date: (220 - i).days.ago, close: 100.0 + i) }
      end

      it "loads enough rows for both sides" do
        results = described_class.call(criteria: criteria, asset_scope: Asset.where(id: long_history.id))

        expect(results.map { |r| r[:asset].id }).to eq([long_history.id])
      end
    end

    context "with an indicator that declares a full window" do
      let(:criteria) do
        ScreenerCriteria.new(indicator_kind: "obv", output: "value", comparator: "is_above", threshold: 0)
      end
      let!(:rose_then_fell) { create(:stock) }

      before do
        30.times { |i| create(:stock_value, asset: rose_then_fell, date: (40 - i).days.ago, close: 100.0 + i, volume: 1_000) }
        6.times { |i| create(:stock_value, asset: rose_then_fell, date: (10 - i).days.ago, close: 120.0 - i, volume: 1_000) }
      end

      it "sees the volume accumulated before the latest bars" do
        results = described_class.call(criteria: criteria, asset_scope: Asset.where(id: rose_then_fell.id))

        expect(results.map { |r| r[:asset].id }).to eq([rose_then_fell.id])
      end
    end

    context "with a criterion that can't size its window" do
      before { allow(IndicatorConfig::REGISTRY.fetch(:rsi)).to receive(:rows_needed).and_raise(NoMethodError) }

      it "fails the scan rather than finding nothing" do
        expect { results }.to raise_error(described_class::UnreadableCriteriaError)
      end
    end
  end
end
