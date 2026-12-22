# frozen_string_literal: true

require "rails_helper"

RSpec.describe Outbox::ProcessEventsJob do
  let(:asset) { create(:stock) }

  it "projects snapshots for an asset-data-updated event and marks it processed" do
    event = create(:outbox_event, asset: asset)
    allow(Indicators::SnapshotProjectionService).to receive(:call)

    described_class.perform_now

    expect(Indicators::SnapshotProjectionService).to have_received(:call).with(asset: asset)
    expect(event.reload.processed_at).to be_present
  end

  it "skips already-processed events" do
    create(:outbox_event, :processed, asset: asset)
    allow(Indicators::SnapshotProjectionService).to receive(:call)

    described_class.perform_now

    expect(Indicators::SnapshotProjectionService).not_to have_received(:call)
  end

  it "declares a single concurrency key so overlapping drains serialize" do
    expect(described_class.concurrency_limit).to eq(1)
    expect(described_class.new.concurrency_key).to eq("#{described_class.name}/outbox_drain")
  end

  it "skips an event another drain processed between the batch read and the lock" do
    event = create(:outbox_event, asset: asset)
    allow(OutboxEvent).to receive(:unprocessed).and_return(OutboxEvent.where(id: event.id))
    allow(Indicators::SnapshotProjectionService).to receive(:call)
    OutboxEvent.where(id: event.id).update_all(processed_at: 1.minute.ago)

    described_class.perform_now

    expect(Indicators::SnapshotProjectionService).not_to have_received(:call)
  end

  it "isolates a failing event so the rest still drain" do
    bad = create(:outbox_event, asset: asset)
    good = create(:outbox_event, asset: create(:stock))
    allow(Indicators::SnapshotProjectionService).to receive(:call) do |asset:|
      raise "boom" if asset.id == bad.aggregate_id

      nil
    end

    described_class.perform_now

    expect(bad.reload.processed_at).to be_nil
    expect(good.reload.processed_at).to be_present
  end

  it "reports a failing event to Sentry" do
    event = create(:outbox_event, asset: asset)
    error = StandardError.new("boom")
    skip_sentry_job_wrapper(described_class)
    allow(Sentry).to receive(:initialized?).and_return(true)
    allow(Sentry).to receive(:capture_exception)
    allow(Indicators::SnapshotProjectionService).to receive(:call).and_raise(error)

    described_class.perform_now

    expect(Sentry).to have_received(:capture_exception).once.with(error, extra: { event_id: event.id })
  end

  it "re-enqueues itself while a full batch remains" do
    stub_const("Outbox::ProcessEventsJob::BATCH_SIZE", 1)
    create(:outbox_event, asset: asset)
    create(:outbox_event, asset: create(:stock))
    allow(Indicators::SnapshotProjectionService).to receive(:call)

    expect { described_class.perform_now }.to have_enqueued_job(described_class)
  end

  context "when a full batch makes zero progress" do
    it "does not re-enqueue" do
      stub_const("Outbox::ProcessEventsJob::BATCH_SIZE", 1)
      create(:outbox_event, asset: asset)
      allow(Indicators::SnapshotProjectionService).to receive(:call).and_raise("boom")

      expect { described_class.perform_now }.not_to have_enqueued_job(described_class)
    end
  end
end
