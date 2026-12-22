# frozen_string_literal: true

require "rails_helper"

RSpec.describe QueueLagWatchdogJob do
  include ActiveSupport::Testing::TimeHelpers

  def enqueue(queue, waiting:, **attributes)
    travel_to(waiting.ago) do
      SolidQueue::Job.create!(queue_name: queue, class_name: "AssetSyncJob", **attributes)
    end
  end

  before do
    skip_sentry_job_wrapper(described_class)
    allow(Sentry).to receive(:initialized?).and_return(true)
    allow(Sentry).to receive(:capture_message)
  end

  it "alerts on a ready imports job waiting past the imports threshold" do
    enqueue("imports", waiting: 2.hours + 10.minutes)

    described_class.perform_now

    expect(Sentry).to have_received(:capture_message)
      .with("QueueLagWatchdogJob: ready jobs stopped draining on imports",
            level: :error, extra: { "imports" => "2 hours and 10 minutes" })
  end

  it "alerts on a critical job after an hour, without the imports allowance" do
    enqueue("critical", waiting: 70.minutes)

    described_class.perform_now

    expect(Sentry).to have_received(:capture_message)
      .with("QueueLagWatchdogJob: ready jobs stopped draining on critical",
            level: :error, extra: { "critical" => "1 hour and 10 minutes" })
  end

  it "alerts once, listing every lagging queue" do
    enqueue("notifications", waiting: 90.minutes)
    enqueue("critical", waiting: 2.hours)
    enqueue("critical", waiting: 70.minutes)
    enqueue("default", waiting: 10.minutes)

    described_class.perform_now

    message = "QueueLagWatchdogJob: ready jobs stopped draining on critical, notifications"
    ages = { "critical" => "2 hours", "notifications" => "1 hour and 30 minutes" }
    expect(Sentry).to have_received(:capture_message).once.with(message, level: :error, extra: ages)
  end

  context "without lag" do
    it "ignores a ready job still within its threshold" do
      enqueue("notifications", waiting: 50.minutes)
      enqueue("imports", waiting: 100.minutes)

      described_class.perform_now

      expect(Sentry).not_to have_received(:capture_message)
    end

    it "ignores a maintenance job queued behind the nightly import fan-out" do
      enqueue("imports", waiting: 100.minutes)
      enqueue("maintenance", waiting: 88.minutes)

      described_class.perform_now

      expect(Sentry).not_to have_received(:capture_message)
    end

    it "ignores an old job scheduled for later" do
      enqueue("imports", waiting: 6.hours, scheduled_at: 7.hours.from_now)
      expect(SolidQueue::ScheduledExecution.count).to eq(1)

      described_class.perform_now

      expect(Sentry).not_to have_received(:capture_message)
    end

    it "ignores an old job blocked by a concurrency limit" do
      SolidQueue::Semaphore.create!(key: "asset_sync/AAPL", value: 0, expires_at: 1.day.from_now)
      enqueue("imports", waiting: 6.hours, concurrency_key: "asset_sync/AAPL")
      expect(SolidQueue::BlockedExecution.count).to eq(1)

      described_class.perform_now

      expect(Sentry).not_to have_received(:capture_message)
    end
  end

  describe "production bulk worker" do
    it "gives every lane it drains after imports the fan-out allowance" do
      workers = YAML.safe_load(ERB.new(Rails.root.join("config/queue.yml").read).result, aliases: true)
                    .fetch("production").fetch("workers")
      bulk_queues = Array(workers.find { |worker| Array(worker["queues"]).include?("imports") }.fetch("queues"))
      behind_imports = bulk_queues.drop_while { |queue| queue != "imports" }

      expect(described_class::THRESHOLDS.values_at(*behind_imports)).to all(eq(2.hours))
    end
  end

  describe "production schedule" do
    let(:task) do
      key, options = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/recurring.yml"))
                                                     .fetch("production")
                                                     .find { |_key, entry| entry["class"] == described_class.name }
      SolidQueue::RecurringTask.from_configuration(key, **options.symbolize_keys)
    end

    it "runs every 15 minutes" do
      start = Time.utc(2026, 10, 25, 10, 0)

      expect(task).to be_valid
      expect(task.next_time_after(start)).to eq(start + 15.minutes)
      expect(task.next_time_after(start + 15.minutes)).to eq(start + 30.minutes)
    end

    it "runs on the critical lane" do
      expect(task.queue_name || described_class.new.queue_name).to eq("critical")
    end
  end
end
