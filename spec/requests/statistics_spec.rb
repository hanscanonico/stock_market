# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Key figures of the indexes" do
  def cache_reads
    keys = []
    subscriber = ActiveSupport::Notifications.subscribe("cache_read.active_support") { |*, payload| keys << payload[:key] }
    yield
    keys
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  it "reads each study once", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    %w[^GSPC ^FCHI].each do |symbol|
      index = create(:index, symbol: symbol, last_synced_at: Time.current)
      seed_steady_closes(index, Date.new(2024, 12, 2)..Date.new(2026, 12, 2), "2025-09-01" => 0.7, "2026-01-05" => 1.5)
      index.update!(current_price: 100, current_price_date: Date.new(2026, 12, 2))
    end
    get statistics_path

    studies = cache_reads { get statistics_path }.grep(%r{/(articles|record_close)/})
    expect(studies.grep(/streaks/).size).to eq(2)
    expect(studies.grep(/record_close/).size).to eq(2)
    expect(studies).to eq(studies.uniq)
  end
end
