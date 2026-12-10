# frozen_string_literal: true

require "rails_helper"

RSpec.describe CatchUpAssetUpdateJob, type: :job do
  include ActiveSupport::Testing::TimeHelpers

  let(:defined_symbols) { [] }

  before { allow(Asset).to receive(:all_symbols_by_category).and_return(stock: defined_symbols) }

  def priced(factory, symbol, date)
    defined_symbols << symbol
    create(factory, symbol: symbol, current_price_date: date)
  end

  def catch_up(at:)
    travel_to(at) { described_class.perform_now(locale: "fr") }
  end

  def enqueued_symbols
    enqueued_jobs.select { |job| job["job_class"] == "SingleAssetUpdateJob" }.map { |job| job["arguments"].first }
  end

  it "runs on the imports lane" do
    expect(described_class.new.queue_name).to eq("imports")
  end

  context "on a Tuesday" do
    let(:tuesday) { Time.utc(2026, 11, 24, 10, 30) }

    before do
      priced(:stock, "UP", Date.new(2026, 11, 23))
      priced(:stock, "LATE", Date.new(2026, 11, 20))
      priced(:crypto, "BTC-USD", Date.new(2026, 11, 23))
      priced(:crypto, "ETH-USD", Date.new(2026, 11, 22))
    end

    it "re-syncs only the assets behind the last session" do
      catch_up(at: tuesday)

      expect(enqueued_symbols).to eq(%w[ETH-USD LATE])
    end

    it "enqueues every SingleAssetUpdateJob in one bulk insert" do
      allow(ActiveJob).to receive(:perform_all_later).and_call_original

      catch_up(at: tuesday)

      both_jobs = contain_exactly(an_instance_of(SingleAssetUpdateJob), an_instance_of(SingleAssetUpdateJob))
      expect(ActiveJob).to have_received(:perform_all_later).once.with(both_jobs)
    end

    it "re-reads their recent history into a catch-up run" do
      catch_up(at: tuesday)

      run = AssetSyncRun.last
      expect([run.source, run.category, run.total_count]).to eq(["catch_up", nil, 2])
      expect(SingleAssetUpdateJob).to have_been_enqueued
        .with("LATE", kind_of(String), "stock", "fr", run_id: run.id)
    end
  end

  context "on a Monday" do
    before do
      priced(:stock, "FRIDAY", Date.new(2026, 11, 20))
      priced(:stock, "THURSDAY", Date.new(2026, 11, 19))
      priced(:crypto, "SATURDAY-USD", Date.new(2026, 11, 21))
      priced(:crypto, "SUNDAY-USD", Date.new(2026, 11, 22))
    end

    it "expects Friday's session for weekday markets and Sunday's for crypto" do
      catch_up(at: Time.utc(2026, 11, 23, 10, 30))

      expect(enqueued_symbols).to eq(%w[SATURDAY-USD THURSDAY])
    end
  end

  context "on a Sunday" do
    before do
      priced(:stock, "FRIDAY", Date.new(2026, 11, 20))
      priced(:crypto, "FRIDAY-USD", Date.new(2026, 11, 20))
    end

    it "leaves weekday markets alone and catches crypto up on Saturday" do
      catch_up(at: Time.utc(2026, 11, 22, 10, 30))

      expect(enqueued_symbols).to eq(%w[FRIDAY-USD])
    end
  end

  context "with every asset up to date" do
    before { priced(:stock, "UP", Date.new(2026, 11, 23)) }

    it "sends no request and still records a completed run" do
      catch_up(at: Time.utc(2026, 11, 24, 10, 30))

      expect(enqueued_symbols).to be_empty
      expect(AssetSyncRun.last).to have_attributes(source: "catch_up", total_count: 0, status: "completed")
    end
  end

  context "with assets the nightly run owns" do
    before do
      priced(:stock, "DEAD", Date.new(2026, 11, 2))
      priced(:stock, "NEVER", nil)
      create(:stock, symbol: "REMOVED", current_price_date: Date.new(2026, 11, 20))
    end

    it "skips stale, never-priced and unconfigured assets" do
      catch_up(at: Time.utc(2026, 11, 24, 10, 30))

      expect(enqueued_symbols).to be_empty
    end
  end
end
