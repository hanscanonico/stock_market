# frozen_string_literal: true

require "rails_helper"

RSpec.describe Maintenance::RetentionJob do
  include ActiveSupport::Testing::TimeHelpers

  describe "stripe_events" do
    def ledger_row(resolved_at, event_created_at: resolved_at)
      StripeEvent.create!(stripe_event_id: "evt_#{SecureRandom.hex(6)}", event_type: "invoice.payment_failed",
                          event_created_at: event_created_at, created_at: resolved_at)
    end

    before { freeze_time }

    it "keeps a row resolved just inside 90 days" do
      row = ledger_row(90.days.ago + 1.second)

      described_class.perform_now

      expect(StripeEvent.exists?(row.id)).to be(true)
    end

    it "deletes a row resolved just outside 90 days" do
      row = ledger_row(90.days.ago - 1.second)

      described_class.perform_now

      expect(StripeEvent.exists?(row.id)).to be(false)
    end

    context "with an old event first delivered recently" do
      it "keeps the row until it has aged out itself" do
        row = ledger_row(1.day.ago, event_created_at: 1.year.ago)

        described_class.perform_now

        expect(StripeEvent.exists?(row.id)).to be(true)
      end
    end
  end

  describe "production schedule" do
    let(:task) do
      key, options = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/recurring.yml"))
                                                     .fetch("production")
                                                     .find { |_key, entry| entry["class"] == described_class.name }
      SolidQueue::RecurringTask.from_configuration(key, **options.symbolize_keys)
    end

    it "runs once a day, clear of the 02:00-07:00 import and morning jobs" do
      midnight = Time.utc(2026, 10, 27)
      first_run = task.next_time_after(midnight)

      expect(task).to be_valid
      expect(task.next_time_after(first_run)).to eq(first_run + 1.day)
      expect(first_run.hour).not_to be_between(2, 7)
    end

    it "runs on the maintenance lane" do
      expect(task.queue_name || described_class.new.queue_name).to eq("maintenance")
    end
  end
end
