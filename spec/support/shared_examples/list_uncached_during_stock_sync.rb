# frozen_string_literal: true

RSpec.shared_examples "a list left uncached during a stock sync" do
  it "stores nothing while a sync moves the stocks one by one" do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    create(:asset_sync_run, :completed, category: "stock", finished_at: 1.day.ago)
    create(:asset_sync_run, category: "stock")
    described_class.call
    seed_asset_values(create(:stock), [Date.new(2026, 12, 18)]) { { close: 100.0 } }

    expect(described_class.call.session_date).to eq(Date.new(2026, 12, 18))
  end
end
