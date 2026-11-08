# frozen_string_literal: true

require "rails_helper"

RSpec.describe MarketDataFreshnessCheckJob do
  include ActiveSupport::Testing::TimeHelpers

  before do
    # sentry-rails' ActiveJob wrapper would call the unconfigured Sentry client once initialized? is stubbed.
    allow_any_instance_of(described_class).to receive(:already_supported_by_sentry_integration?).and_return(true)
    allow(Sentry).to receive(:initialized?).and_return(true)
    allow(Sentry).to receive(:capture_message)
  end

  def expect_alert(message)
    expect(Sentry).to have_received(:capture_message).once.with("#{described_class.name}: #{message}", level: :error)
  end

  def complete_every_category(except: [])
    (Asset::CATEGORIES - except).map do |category|
      create(:asset_sync_run, :completed, category: category, finished_at: 3.hours.ago)
    end
  end

  it "alerts on a stalled run" do
    complete_every_category
    run = create(:asset_sync_run, :stalled, category: "stock")

    described_class.perform_now

    expect_alert("stalled runs ##{run.id} (stock)")
  end

  it "alerts on a category whose last completed scheduled run is older than the freshness window" do
    complete_every_category(except: %w[interest_rate])
    create(:asset_sync_run, :completed, category: "interest_rate", finished_at: 27.hours.ago)

    described_class.perform_now

    expect_alert("no completed scheduled run in 26 hours for interest_rate")
  end

  it "counts a category synced only by an admin run as missing" do
    complete_every_category(except: %w[etf])
    create(:asset_sync_run, :completed, source: "admin", category: "etf", finished_at: 1.hour.ago)

    described_class.perform_now

    expect_alert("no completed scheduled run in 26 hours for etf")
  end

  it "alerts on a scheduled run that completed with a failure share above the threshold" do
    complete_every_category
    run = create(:asset_sync_run, :completed, category: "index", total_count: 10, succeeded_count: 7, failed_count: 3,
                                              finished_at: 2.hours.ago)

    described_class.perform_now

    expect_alert("failing runs ##{run.id} (index, 30% failed)")
  end

  describe "a price source serving a share of the assets" do
    let(:stock_run) { complete_every_category.find { |run| run.category == "stock" } }

    def attempts(count, source, failed: 0)
      create_list(:asset_sync_attempt, count - failed, run: stock_run, price_source: source)
      create_list(:asset_sync_attempt, failed, :failed, run: stock_run, price_source: source)
    end

    it "alerts on its failure share above the threshold, though no run's crosses it" do
      attempts(8, "yfinance")
      attempts(2, "yahoo", failed: 1)

      described_class.perform_now

      expect_alert("failing price sources yahoo (1 of 2 failed)")
    end

    it "tolerates a failure share at the threshold" do
      attempts(5, "yahoo", failed: 1)

      described_class.perform_now

      expect(Sentry).not_to have_received(:capture_message)
    end

    it "leaves out runs an admin started" do
      admin_run = create(:asset_sync_run, :completed, source: "admin", category: "stock", finished_at: 1.hour.ago)
      complete_every_category
      create(:asset_sync_attempt, :failed, run: admin_run, price_source: "yahoo")

      described_class.perform_now

      expect(Sentry).not_to have_received(:capture_message)
    end

    it "leaves out runs still going or completed before the lookback" do
      complete_every_category
      [create(:asset_sync_run, category: "stock"),
       create(:asset_sync_run, :completed, category: "stock", finished_at: 25.hours.ago)].each do |run|
        create(:asset_sync_attempt, :failed, run: run, price_source: "yahoo")
      end

      described_class.perform_now

      expect(Sentry).not_to have_received(:capture_message)
    end
  end

  it "combines every condition that holds into one alert" do
    complete_every_category(except: %w[interest_rate commodity])
    stalled = create(:asset_sync_run, :stalled, category: "interest_rate")
    failing = create(:asset_sync_run, :completed, category: "crypto", total_count: 4, failed_count: 2,
                                                  finished_at: 1.hour.ago)

    described_class.perform_now

    expect_alert("stalled runs ##{stalled.id} (interest_rate); no completed scheduled run in 26 hours for commodity, interest_rate; " \
                 "failing runs ##{failing.id} (crypto, 50% failed)")
  end

  context "with a healthy sync" do
    it "ignores a stalled run that started before the freshness window" do
      complete_every_category
      create(:asset_sync_run, :stalled, category: "stock", created_at: 27.hours.ago)

      described_class.perform_now

      expect(Sentry).not_to have_received(:capture_message)
    end

    it "stays quiet after a clean night with every category completed" do
      complete_every_category

      described_class.perform_now

      expect(Sentry).not_to have_received(:capture_message)
    end

    it "tolerates a failure share at the threshold" do
      complete_every_category
      create(:asset_sync_run, :completed, category: "stock", total_count: 10, failed_count: 2, finished_at: 1.hour.ago)

      described_class.perform_now

      expect(Sentry).not_to have_received(:capture_message)
    end

    it "stays quiet for runs still inside the 02:00-06:00 import window" do
      schedule = %w[stock crypto index foreign_exchange commodity etf interest_rate]
      tonight = Time.zone.today.beginning_of_day + 2.hours
      schedule.each_with_index do |category, slot|
        started_at = tonight - 1.day + (30 * slot).minutes
        create(:asset_sync_run, :completed, category: category, created_at: started_at,
                                            finished_at: started_at + 10.minutes)
      end

      travel_to(tonight + 3.hours + 45.minutes) do
        schedule.first(7).each_with_index do |category, slot|
          started_at = tonight + (30 * slot).minutes
          create(:asset_sync_run, :completed, category: category, created_at: started_at,
                                              finished_at: started_at + 10.minutes)
        end
        create(:asset_sync_run, category: "interest_rate", created_at: 15.minutes.ago)

        described_class.perform_now
      end

      expect(Sentry).not_to have_received(:capture_message)
    end
  end

  describe "production schedule" do
    let(:task) do
      key, options = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/recurring.yml"))
                                                     .fetch("production")
                                                     .find { |_key, entry| entry["class"] == described_class.name }
      SolidQueue::RecurringTask.from_configuration(key, **options.symbolize_keys)
    end

    it "runs hourly" do
      start = Time.utc(2026, 10, 25, 10, 0)

      expect(task).to be_valid
      expect(task.next_time_after(start + 1.hour) - task.next_time_after(start)).to eq(1.hour)
    end

    it "runs on the maintenance lane" do
      expect(task.queue_name || described_class.new.queue_name).to eq("maintenance")
    end
  end
end
