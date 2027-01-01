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

  describe "what comes closest" do
    def closest_to(**condition)
      asked = ScreenerCriteria.new(indicator_kind: "rsi", period: 14, output: "value", **condition)
      described_class.call(criteria: asked, asset_scope: Asset.where(id: [stock_a.id, stock_b.id, stock_c.id])).closest
    end

    it "is the nearest value to the number asked first, without those that can't be read", :aggregate_failures do
      expect(closest_to(comparator: "is_below", threshold: -1).pluck(:asset, :value)).to eq([[stock_b, 0], [stock_a, 100]])
      expect(closest_to(comparator: "is_above", threshold: 100).pluck(:asset)).to eq([stock_a, stock_b])
    end

    it "leaves out what is past the number a crossing is asked of" do
      expect(closest_to(comparator: "crosses_below", threshold: 50).pluck(:asset)).to eq([stock_a])
    end

    it "holds a few" do
      stub_const("#{described_class}::CLOSEST", 1)

      expect(closest_to(comparator: "is_below", threshold: -1).pluck(:asset)).to eq([stock_b])
    end

    it "is nothing beside a match, between two indicators, or for one in the asset's currency", :aggregate_failures do
      expect(closest_to(comparator: "is_below", threshold: 50)).to be_empty
      expect(closest_to(comparator: "crosses_above", compare_kind: "stochastic", compare_period: 14, compare_output: "k")).to be_empty
      expect(closest_to(indicator_kind: "sma", period: 2, comparator: "is_below", threshold: 1)).to be_empty
    end
  end

  describe ".call" do
    subject(:results) do
      described_class.call(criteria: criteria, asset_scope: Asset.where(id: [stock_a.id, stock_b.id, stock_c.id])).matches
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
        results = described_class.call(criteria: criteria, asset_scope: Asset.where(id: long_history.id)).matches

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
        results = described_class.call(criteria: criteria, asset_scope: Asset.where(id: rose_then_fell.id)).matches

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

  describe "those that could come to match during a session" do
    def asset(category, closes)
      create(category).tap { |made| seed_asset_values(made, Array.new(closes.size) { |i| (closes.size - i).days.ago.to_date }) { |_, i| { close: closes[i] } } }
    end

    def near(**condition)
      criteria = ScreenerCriteria.new(indicator_kind: "price", output: "value", comparator: "is_above", threshold: 100, **condition)
      described_class.call(criteria: criteria, asset_scope: Asset.all).near
    end

    before { [stock_a, stock_b, stock_c].each(&:destroy!) }

    it "are ranked by the days that their usual move takes to the condition", :aggregate_failures do
      calm = asset(:stock, [98.1, 98.0, 98.1, 98.0, 98.1])
      wild = asset(:stock, [80.0, 90.0, 80.0, 90.0, 80.0])
      asset(:stock, [99.0, 98.0, 99.0, 98.0, 101.0])
      asset(:stock, [99.0] * 5)

      expect(near).to eq([wild.symbol, calm.symbol])
      expect(near(comparator: "crosses_above")).to eq([wild.symbol, calm.symbol])
      stub_const("#{described_class}::NEAR", 1)
      expect(near).to eq([wild.symbol])
    end

    it "are measured over several days, and only those their indicator covers", :aggregate_failures do
      jumpy = asset(:stock, [90.0, 98.0, 90.0, 98.0, 98.5])
      wild = asset(:stock, [80.0, 90.0, 80.0, 90.0, 80.0])
      expect(near).to eq([jumpy.symbol, wild.symbol])

      steady = asset(:stock, Array.new(40) { |i| 90.0 + (3 * (i % 4)) })
      just_covered = asset(:stock, Array.new(15) { |i| 90.0 + (i % 3) })
      expect(near(indicator_kind: "sma", period: 14)).to eq([steady.symbol, just_covered.symbol])
    end

    it "leave out the assets whose high and low an indicator needs but the source can't give", :aggregate_failures do
      closes = Array.new(40) { |i| 90.0 + (i % 3) }
      stock = asset(:stock, closes)
      euro = asset(:foreign_exchange, closes)

      expect(near(indicator_kind: "williams_r", period: 14, threshold: 0)).to eq([stock.symbol])
      expect(near(indicator_kind: "sma", period: 14)).to contain_exactly(stock.symbol, euro.symbol)
      expect(near(indicator_kind: "mfi", period: 14)).to be_empty
    end
  end
end
