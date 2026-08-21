# frozen_string_literal: true

require "rails_helper"

# Guards the job-lane taxonomy documented in config/queue.yml. A slow import must
# never share a lane with time-sensitive money/settlement work or user-facing
# delivery, so each job's queue is asserted explicitly here.
RSpec.describe "Job queue routing" do
  {
    "critical" => [StripeWebhookJob, Arena::OpenAgentRoundJob],
    "arena" => [Arena::DailyJob],
    "imports" => [DailyAssetUpdateJob, SingleAssetUpdateJob, SingleAssetImportJob],
    "notifications" => [EvaluateIndicatorAlertsJob],
    "maintenance" => [GenerateSitemapJob, DatabasePrewarmJob, Arena::HealthCheckJob, Outbox::ProcessEventsJob,
                      EvaluateSavedScreenersJob]
  }.each do |queue, jobs|
    jobs.each do |job|
      it "routes #{job} to the #{queue} lane" do
        expect(job.new.queue_name).to eq(queue)
      end
    end
  end

  it "routes mailer deliveries to the notifications lane" do
    user = create(:user)

    expect { IndicatorAlertMailer.triggered(user, []).deliver_later }
      .to have_enqueued_mail(IndicatorAlertMailer, :triggered).with(user, []).on_queue("notifications")
  end
end
