# frozen_string_literal: true

require "rails_helper"

RSpec.describe DatabasePrewarmJob do
  describe "#perform" do
    it "loads assets and recent values without raising" do
      stock = create(:stock, symbol: "PRE", currency: "USD")
      create(:stock_value, asset: stock, date: Date.current)
      create(:stock_value, asset: stock, date: 2.years.ago)

      expect { described_class.perform_now }.not_to raise_error
    end

    it "queries assets ordered by symbol and by name and each category" do
      expect(Asset).to receive(:order).with(:symbol).and_call_original
      expect(Asset).to receive(:order).with(:name).and_call_original
      expect(Asset).to receive(:by_type).exactly(Asset::CATEGORIES.size).times.and_call_original

      described_class.perform_now
    end

    it "does not instantiate AssetValue records" do
      stock = create(:stock, symbol: "PRE", currency: "USD")
      create(:stock_value, asset: stock, date: Date.current)

      expect(Assets::Value).not_to receive(:instantiate)
      expect(ActiveRecord::Base.connection).to receive(:select_all).at_least(:once).and_call_original

      described_class.perform_now
    end
  end
end
