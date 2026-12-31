# frozen_string_literal: true

require "rails_helper"

RSpec.describe ConsumerPricesRefreshJob do
  include ActiveSupport::Testing::TimeHelpers

  before do
    allow(Sentry).to receive(:initialized?).and_return(true)
    allow(Sentry).to receive(:capture_message)
    stub_const("ConsumerPrices::RefreshService::ENDPOINT", "#{unreachable_url}/data/")
  end

  def store_newest(month, on:) = travel_to(on) { create(:consumer_price, month: month) }

  it "says nothing while the newest month came less than two months ago" do
    store_newest(Date.new(2026, 10), on: Time.zone.local(2026, 1, 1))
    store_newest(Date.new(2026, 11), on: Time.zone.local(2026, 12, 10, 14))
    travel_to(Time.zone.local(2027, 2, 10, 13)) { described_class.perform_now }

    expect(Sentry).not_to have_received(:capture_message)
  end

  it "speaks up once no month has come for two months, the office out of reach" do
    store_newest(Date.new(2026, 11), on: Time.zone.local(2026, 12, 10, 14))
    travel_to(Time.zone.local(2027, 2, 10, 15)) { described_class.perform_now }

    expect(Sentry).to have_received(:capture_message).once.with(
      "ConsumerPricesRefreshJob: no new month of US consumer prices in 2 months", level: :error, extra: { newest: "2026-11-01" }
    )
  end

  context "without any month stored" do
    before { allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new) }

    it "waits a few days for a first fill before it speaks up", :aggregate_failures do
      travel_to(Time.zone.local(2027, 1, 1)) { described_class.perform_now }
      travel_to(Time.zone.local(2027, 1, 3, 23)) { described_class.perform_now }
      expect(Sentry).not_to have_received(:capture_message)

      travel_to(Time.zone.local(2027, 1, 4, 1)) { described_class.perform_now }
      expect(Sentry).to have_received(:capture_message).once.with(
        "ConsumerPricesRefreshJob: no US consumer prices stored 3 days after the first try",
        level: :error, extra: { first_try: "2027-01-01T00:00:00Z" }
      )
    end
  end

  it "runs one at a time, as a second first fill would spend the day's requests" do
    expect([described_class.concurrency_limit, described_class.concurrency_on_conflict]).to eq([1, :discard])
  end
end
