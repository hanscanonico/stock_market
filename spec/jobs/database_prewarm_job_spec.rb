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

    it "scans recent asset values without selecting whole rows" do
      stock = create(:stock, symbol: "PRE", currency: "USD")
      create(:stock_value, asset: stock, date: Date.current)

      queries = capture_queries { described_class.perform_now }

      value_queries = queries.grep(/asset_values/)
      expect(value_queries).not_to be_empty
      expect(value_queries).to all(match(/count\(\*\), sum\(close\)/))
    end

    it "scans assets without selecting whole rows" do
      create(:stock, symbol: "PRE", currency: "USD")

      queries = capture_queries { described_class.perform_now }

      expect(queries.grep(/SELECT "assets"\.\* FROM "assets"/)).to be_empty
    end

    def capture_queries
      queries = []
      subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
        queries << payload[:sql]
      end
      yield
      queries
    ensure
      ActiveSupport::Notifications.unsubscribe(subscriber)
    end
  end
end
