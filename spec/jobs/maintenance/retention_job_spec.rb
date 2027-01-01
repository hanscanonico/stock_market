# frozen_string_literal: true

require "rails_helper"

RSpec.describe Maintenance::RetentionJob do
  include ActiveSupport::Testing::TimeHelpers

  describe "stripe_events" do
    before { freeze_time }

    it "keeps a row resolved just inside 90 days" do
      row = create(:stripe_event, created_at: 90.days.ago + 1.second)

      described_class.perform_now

      expect(StripeEvent.exists?(row.id)).to be(true)
    end

    it "deletes a row resolved just outside 90 days" do
      row = create(:stripe_event, created_at: 90.days.ago - 1.second)

      described_class.perform_now

      expect(StripeEvent.exists?(row.id)).to be(false)
    end

    context "with an old event first delivered recently" do
      it "keeps the row until it has aged out itself" do
        row = create(:stripe_event, created_at: 1.day.ago, event_created_at: 1.year.ago)

        described_class.perform_now

        expect(StripeEvent.exists?(row.id)).to be(true)
      end
    end
  end

  describe "outbox_events" do
    before { freeze_time }

    it "keeps an event processed just inside 30 days" do
      row = create(:outbox_event, processed_at: 30.days.ago + 1.second)

      described_class.perform_now

      expect(OutboxEvent.exists?(row.id)).to be(true)
    end

    it "deletes an event processed just outside 30 days" do
      row = create(:outbox_event, processed_at: 30.days.ago - 1.second)

      described_class.perform_now

      expect(OutboxEvent.exists?(row.id)).to be(false)
    end

    it "keeps an old unprocessed event" do
      row = create(:outbox_event, created_at: 1.year.ago, processed_at: nil)

      described_class.perform_now

      expect(OutboxEvent.exists?(row.id)).to be(true)
    end
  end

  describe "asset_sync_runs and their attempts" do
    before { freeze_time }

    it "keeps a completed run created just inside 90 days, with its attempts" do
      run = create(:asset_sync_run, :completed, created_at: 90.days.ago + 1.second)
      attempt = create(:asset_sync_attempt, run:)

      described_class.perform_now

      expect([AssetSyncRun.exists?(run.id), AssetSyncAttempt.exists?(attempt.id)]).to eq([true, true])
    end

    it "deletes a completed run created just outside 90 days, with its attempts" do
      run = create(:asset_sync_run, :completed, created_at: 90.days.ago - 1.second)
      attempt = create(:asset_sync_attempt, run:)

      described_class.perform_now

      expect([AssetSyncRun.exists?(run.id), AssetSyncAttempt.exists?(attempt.id)]).to eq([false, false])
    end

    it "keeps an old run that is still running, with its attempts" do
      run = create(:asset_sync_run, status: "running", created_at: 1.year.ago)
      attempt = create(:asset_sync_attempt, run:, created_at: 1.year.ago)

      described_class.perform_now

      expect([AssetSyncRun.exists?(run.id), AssetSyncAttempt.exists?(attempt.id)]).to eq([true, true])
    end

    it "survives a run crossing the 90-day line while the sweep is running" do
      run = create(:asset_sync_run, :completed, created_at: 90.days.ago + 1.second)
      attempt = create(:asset_sync_attempt, run:)
      allow(AssetSyncAttempt).to receive(:where).and_wrap_original do |original, *args, **options|
        travel 5.seconds
        original.call(*args, **options)
      end

      described_class.perform_now

      expect([AssetSyncRun.exists?(run.id), AssetSyncAttempt.exists?(attempt.id)]).to eq([true, true])
    end

    it "ages a kept run's attempts with the run, not by their own date" do
      run = create(:asset_sync_run, :completed, created_at: 1.day.ago)
      attempt = create(:asset_sync_attempt, run:, created_at: 1.year.ago)

      described_class.perform_now

      expect(AssetSyncAttempt.exists?(attempt.id)).to be(true)
    end
  end

  describe "asset_sync_attempts with no run" do
    before { freeze_time }

    it "keeps an attempt created just inside 90 days" do
      attempt = create(:asset_sync_attempt, run: nil, created_at: 90.days.ago + 1.second)

      described_class.perform_now

      expect(AssetSyncAttempt.exists?(attempt.id)).to be(true)
    end

    it "deletes an attempt created just outside 90 days" do
      attempt = create(:asset_sync_attempt, run: nil, created_at: 90.days.ago - 1.second)

      described_class.perform_now

      expect(AssetSyncAttempt.exists?(attempt.id)).to be(false)
    end
  end

  describe "screener_usages" do
    before { freeze_time }

    it "keeps a usage scanned exactly 7 days ago" do
      row = create(:screener_usage, scan_date: 7.days.ago.to_date)

      described_class.perform_now

      expect(ScreenerUsage.exists?(row.id)).to be(true)
    end

    it "deletes a usage scanned 8 days ago" do
      row = create(:screener_usage, scan_date: 8.days.ago.to_date)

      described_class.perform_now

      expect(ScreenerUsage.exists?(row.id)).to be(false)
    end
  end

  describe "assistant_usages" do
    it "keeps the counts of the last 90 days" do
      user = create(:user)
      kept, expired = [90, 91].map { |days| AssistantUsage.create!(user: user, used_on: days.days.ago, calls: 1) }

      described_class.perform_now

      expect(AssistantUsage.all).to eq([kept])
      expect(AssistantUsage).not_to exist(expired.id)
    end
  end

  describe "unconfirmed users" do
    before { freeze_time }

    it "keeps an unconfirmed signup younger than 7 days" do
      user = create(:user, :unconfirmed, created_at: 7.days.ago + 1.second)

      described_class.perform_now

      expect(User.exists?(user.id)).to be(true)
    end

    it "deletes an unconfirmed signup older than 7 days" do
      user = create(:user, :unconfirmed, created_at: 7.days.ago - 1.second)

      described_class.perform_now

      expect(User.exists?(user.id)).to be(false)
    end

    it "keeps an old confirmed account" do
      user = create(:user, created_at: 1.year.ago)

      described_class.perform_now

      expect(User.exists?(user.id)).to be(true)
    end
  end

  describe "cross_email_mailboxes" do
    before { freeze_time }

    it "forgets a mailbox 30 days after its confirmation, and no sooner", :aggregate_failures do
      kept = CrossEmailMailbox.create!(digest: "kept", created_at: 30.days.ago + 1.second)
      CrossEmailMailbox.create!(digest: "gone", created_at: 30.days.ago - 1.second)

      described_class.perform_now

      expect(CrossEmailMailbox.all).to eq([kept])
    end
  end

  describe "cross_emails" do
    before { freeze_time }

    it "keeps an unconfirmed address just under 2 days" do
      row = create(:cross_email, created_at: 2.days.ago + 1.second)

      described_class.perform_now

      expect(CrossEmail.exists?(row.id)).to be(true)
    end

    it "deletes an unconfirmed address just over 2 days" do
      row = create(:cross_email, created_at: 2.days.ago - 1.second)

      described_class.perform_now

      expect(CrossEmail.exists?(row.id)).to be(false)
    end

    it "keeps a confirmed address left long ago, until a year after its confirmation" do
      row = create(:cross_email, created_at: 1.year.ago - 1.day, confirmed_at: 1.year.ago + 1.second)

      described_class.perform_now

      expect(CrossEmail.exists?(row.id)).to be(true)
    end

    it "deletes a confirmed address a year after its confirmation" do
      row = create(:cross_email, created_at: 1.year.ago - 1.day, confirmed_at: 1.year.ago - 1.second)

      described_class.perform_now

      expect(CrossEmail.exists?(row.id)).to be(false)
    end
  end

  describe "contests" do
    it "deletes a contest and its players 90 days after its last day" do
      kept = create(:contest, starts_on: 120.days.ago.to_date, ends_on: 90.days.ago.to_date)
      expired = create(:contest, starts_on: 121.days.ago.to_date, ends_on: 91.days.ago.to_date)
      create(:contest_player, contest: expired, asset_ids: Array.new(5) { create(:stock).id })

      described_class.perform_now

      expect(Contest.all).to eq([kept])
      expect(ContestPlayer.count).to eq(0)
    end
  end

  describe "assistants connected by signing in" do
    let(:assistant) { Assistants::RegistrationService.call(name: "Helper", redirect_uris: ["https://a.example/"]).assistant }

    def token(**) = Doorkeeper::AccessToken.create!(application: assistant, resource_owner_id: create(:user).id, scopes: "assistant", **)

    before { assistant.update!(created_at: 91.days.ago) }

    it "deletes one that no one uses any more, with its old tokens", :aggregate_failures do
      token(revoked_at: 91.days.ago)
      described_class.perform_now

      expect(Doorkeeper::AccessToken.count).to eq(0)
      expect(Doorkeeper::Application.count).to eq(0)
    end

    it "keeps one still connected, however long ago", :aggregate_failures do
      connected = token(created_at: 1.year.ago)
      described_class.perform_now

      expect(Doorkeeper::AccessToken.all).to contain_exactly(connected)
      expect(Doorkeeper::Application.all).to contain_exactly(assistant)
    end

    it "keeps one that was disconnected lately, so that it can connect again" do
      token(revoked_at: 89.days.ago)

      expect { described_class.perform_now }.not_to change(Doorkeeper::Application, :count)
    end
  end

  describe "logging" do
    before { allow(Rails.logger).to receive(:info) }

    it "reports the deleted row count for every table" do
      create(:outbox_event, processed_at: 31.days.ago)
      create(:outbox_event, processed_at: 32.days.ago)
      run = create(:asset_sync_run, :completed, created_at: 91.days.ago)
      create_list(:asset_sync_attempt, 3, run:)
      create(:screener_usage, scan_date: 8.days.ago.to_date)
      AssistantUsage.create!(user: create(:user), used_on: 91.days.ago)

      described_class.perform_now

      expect(Rails.logger).to have_received(:info).with(
        "Retention sweep deleted stripe_events=0 outbox_events=2 asset_sync_attempts=3 " \
        "asset_sync_runs=1 screener_usages=1 assistant_usages=1 oauth_access_grants=0 oauth_access_tokens=0 " \
        "unconfirmed_cross_emails=0 cross_emails=0 cross_email_mailboxes=0 oauth_applications=0 unconfirmed_letters=0 " \
        "held_letters=0 letter_mailboxes=0 contests=0 unconfirmed_users=0"
      )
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
