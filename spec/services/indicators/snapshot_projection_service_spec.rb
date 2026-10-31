# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::SnapshotProjectionService do
  let(:asset) { create(:stock) }

  def seed_history(count: 60)
    count.times do |i|
      create(:stock_value, asset: asset, date: Date.current - (count - 1 - i).days, base_price: 100 + i)
    end
  end

  context "without active alerts on the asset" do
    it "writes no snapshots" do
      seed_history
      expect { described_class.call(asset: asset) }.not_to change(IndicatorSnapshot, :count)
    end
  end

  context "with an active threshold alert" do
    before do
      seed_history
      create(:indicator_alert, asset: asset, indicator_kind: "sma", period: 20, output: "value",
                               comparator: "is_above", threshold: 50)
    end

    it "projects one snapshot for the referenced spec" do
      expect { described_class.call(asset: asset) }.to change(IndicatorSnapshot, :count).by(1)
      snapshot = IndicatorSnapshot.last
      expect(snapshot.spec_key).to eq("sma|20||value")
      expect(snapshot.date).to eq(asset.asset_values.maximum(:date))
    end

    it "stores exactly what the on-demand resolver would compute (correct by construction)" do
      described_class.call(asset: asset)
      rows = Assets::Value.where(asset_id: asset.id).trailing(IndicatorConfig::FULL_WINDOW)
      expected = Indicators::SeriesResolverService.call(
        asset_values: rows, kind: "sma", period: 20, params: {}, output: "value"
      ).compact.last
      expect(IndicatorSnapshot.last.value).to be_within(1e-6).of(expected)
    end

    it "is idempotent — re-running overwrites rather than duplicating" do
      described_class.call(asset: asset)
      expect { described_class.call(asset: asset) }.not_to change(IndicatorSnapshot, :count)
    end
  end

  context "with an indicator-vs-indicator alert" do
    before do
      seed_history
      create(:indicator_alert, :series_comparison, asset: asset, indicator_kind: "sma", period: 20, output: "value")
    end

    it "projects both the subject and the compare spec" do
      expect { described_class.call(asset: asset) }.to change(IndicatorSnapshot, :count).by(2)
      expect(IndicatorSnapshot.pluck(:spec_key)).to contain_exactly("sma|20||value", "sma|50||value")
    end
  end

  context "with the same spec referenced by two alerts" do
    before do
      seed_history
      create(:indicator_alert, asset: asset, indicator_kind: "sma", period: 20, output: "value", comparator: "is_above", threshold: 10)
      create(:indicator_alert, asset: asset, indicator_kind: "sma", period: 20, output: "value", comparator: "is_below", threshold: 999, user: create(:user))
    end

    it "computes the shared spec once" do
      expect { described_class.call(asset: asset) }.to change(IndicatorSnapshot, :count).by(1)
    end
  end

  context "without enough history" do
    it "writes nothing" do
      create(:stock_value, asset: asset, date: Date.current, base_price: 100)
      create(:indicator_alert, asset: asset, indicator_kind: "sma", period: 20, output: "value")
      expect { described_class.call(asset: asset) }.not_to change(IndicatorSnapshot, :count)
    end
  end
end
