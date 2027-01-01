# frozen_string_literal: true

require "rails_helper"

RSpec.describe Funnel::TrackService do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:consenting_user) { create(:user, analytics_consented_at: 1.day.ago) }

  before { allow(PosthogSettings).to receive(:key).and_return("phc_test") }

  context "with a user who consented" do
    it "enqueues the event under the id the browser identifies them with", :aggregate_failures do
      freeze_time do
        described_class.call(user: consenting_user, event: :paywall_viewed, properties: { via: "gate" })

        expect(enqueued_jobs.size).to eq(1)
        job = ActiveJob::Arguments.deserialize(enqueued_jobs.first["arguments"]).first.symbolize_keys
        expect(enqueued_jobs.first["job_class"]).to eq("FunnelEventJob")
        expect(job).to include(event: "paywall_viewed", distinct_id: consenting_user.id.to_s,
                               timestamp: Time.current.iso8601(6))
        expect(job[:uuid]).to match(/\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/)
        expect(job[:properties].symbolize_keys).to eq(
          via: "gate", plan: "free", role: "user",
          "$set": { "$internal_or_test_user" => false, "name" => "User #{consenting_user.id}" }
        )
      end
    end
  end

  context "with an admin who consented" do
    it "tags their PostHog person as internal so the test-account filter drops them" do
      admin = create(:user, role: :admin, analytics_consented_at: 1.day.ago)

      described_class.call(user: admin, event: :activated)

      job = ActiveJob::Arguments.deserialize(enqueued_jobs.first["arguments"]).first.symbolize_keys
      expect(job[:properties].symbolize_keys[:$set]).to eq(
        "$internal_or_test_user" => true, "name" => "Internal #{admin.id}"
      )
    end
  end

  context "with a visitor without an account" do
    it "counts the event of one who accepted analytics in this browser, as nobody", :aggregate_failures do
      described_class.call(user: nil, consented: true, event: :contest_joined, properties: { players: 2 })

      job = ActiveJob::Arguments.deserialize(enqueued_jobs.sole["arguments"]).first.symbolize_keys
      expect(job[:distinct_id]).to match(/\A\h{8}-\h{4}-/)
      expect(job[:properties].symbolize_keys).to eq(players: 2, "$process_person_profile": false)
    end

    it "counts nothing for one who did not" do
      described_class.call(user: nil, event: :contest_started)

      expect(enqueued_jobs).to be_empty
    end
  end

  context "with a user who never consented" do
    it "sends nothing" do
      user = create(:user, analytics_consented_at: nil)

      expect { described_class.call(user: user, event: :signed_up) }.not_to have_enqueued_job(FunnelEventJob)
    end
  end

  context "without a PostHog key" do
    it "sends nothing" do
      allow(PosthogSettings).to receive(:key).and_return(nil)

      expect { described_class.call(user: consenting_user, event: :signed_up) }
        .not_to have_enqueued_job(FunnelEventJob)
    end
  end

  context "with an event outside the funnel" do
    it "refuses it, so a typo cannot start a new event name in PostHog" do
      expect { described_class.call(user: consenting_user, event: :sign_up) }
        .to raise_error(ArgumentError, /sign_up/)
    end
  end

  context "inside a transaction" do
    it "waits for the commit" do
      expect do
        User.transaction do
          described_class.call(user: consenting_user, event: :signed_up)
          expect(enqueued_jobs).to be_empty
        end
      end.to have_enqueued_job(FunnelEventJob)
    end

    it "drops the event if the transaction rolls back" do
      user = consenting_user

      expect do
        User.transaction do
          described_class.call(user: user, event: :signed_up)
          raise ActiveRecord::Rollback
        end
      end.not_to have_enqueued_job(FunnelEventJob)
    end
  end

  context "with the queue unavailable" do
    it "does not break the action it decorates" do
      allow(FunnelEventJob).to receive(:perform_later).and_raise(ActiveRecord::ConnectionNotEstablished)

      expect { described_class.call(user: consenting_user, event: :checkout_started) }.not_to raise_error
    end
  end
end
