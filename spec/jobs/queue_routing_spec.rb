# frozen_string_literal: true

require "rails_helper"

# Guards the job-lane taxonomy documented in config/queue.yml. A slow import must
# never share a lane with time-sensitive money/settlement work or user-facing
# delivery, so each job's queue is asserted explicitly here, and every lane must
# be picked up by a production worker exactly as Solid Queue resolves the config.
RSpec.describe "Job queue routing" do
  lanes = {
    "critical" => [StripeWebhookJob, Arena::OpenAgentRoundJob],
    "arena" => [Arena::DailyJob],
    "imports" => [DailyAssetUpdateJob, SingleAssetUpdateJob, SingleAssetImportJob],
    "notifications" => [EvaluateIndicatorAlertsJob],
    "maintenance" => [GenerateSitemapJob, DatabasePrewarmJob, Arena::HealthCheckJob, Outbox::ProcessEventsJob,
                      EvaluateSavedScreenersJob]
  }

  lanes.each do |queue, jobs|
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

  describe "production workers" do
    production_workers = YAML.safe_load(ERB.new(Rails.root.join("config/queue.yml").read).result, aliases: true)
                             .fetch("production").fetch("workers")
    served_queues = production_workers.flat_map do |worker|
      SolidQueue::QueueSelector.new(worker.fetch("queues"), SolidQueue::ReadyExecution).raw_queues
    end

    lanes.each_key do |queue|
      it "serve the #{queue} lane" do
        expect(served_queues).to include(queue)
      end
    end
  end
end
