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

    it "stores the value the alert's condition is tested against" do
      alert = IndicatorAlert.last
      answer = Indicators::ConditionEvaluationService.answers([[alert, asset]]).fetch([alert, asset])

      described_class.call(asset: asset)

      expect(IndicatorSnapshot.last.value).to be_within(1e-6).of(answer.value)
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

  context "with one reading too large for the column" do
    let(:crypto) { create(:crypto) }

    before do
      dates = (1..40).map { |i| Date.current - (40 - i).days }
      seed_asset_values(crypto, dates) do |_, i|
        { open: 80_000.0 - (1000 * i), close: 80_000.0 - (1000 * i), volume: 48_000_000_000 }
      end
      create(:indicator_alert, asset: crypto, indicator_kind: "rsi", period: 14, output: "value",
                               comparator: "is_below", threshold: 50)
      create(:indicator_alert, asset: crypto, indicator_kind: "force_index", period: 9, output: "value",
                               comparator: "is_below", threshold: 0, user: create(:user))
    end

    it "records the reading that fits and skips the other" do
      described_class.call(asset: crypto)
      expect(IndicatorSnapshot.pluck(:spec_key)).to contain_exactly("rsi|14||value")
    end

    it "counts only the recorded reading" do
      expect(described_class.call(asset: crypto)).to eq(1)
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
