# frozen_string_literal: true

require "rails_helper"

# Guards the lane taxonomy in config/queue.yml (docs/adr/0001-market-data-freshness.md): every job's lane,
# and every lane served by a production worker as Solid Queue resolves the config.
RSpec.describe "Job queue routing" do
  lanes = {
    "default" => [FunnelEventJob, UseNewCardJob],
    "critical" => [StripeWebhookJob, Arena::OpenAgentRoundJob, QueueLagWatchdogJob],
    "arena" => [Arena::DailyJob, Arena::MonkeysJob, Arena::LettersJob, Contests::LineupJob],
    "imports" => [DailyAssetUpdateJob, CatchUpAssetUpdateJob, AssetSyncJob, ConsumerPricesRefreshJob],
    "notifications" => [EvaluateIndicatorAlertsJob, Arena::TradeEmailsJob, Arena::FollowEmailsJob,
                        Arena::ClaudeEmailsJob, EmailDeliveryJob, AccountEmailJob, PushNewsJob, PushAlertsJob,
                        PushNotificationJob, PushWatchlistMovesJob, Arena::PushUpcomingTradesJob, WelcomeEmailsJob,
                        KeepToPlanJob, RenewalNoticesJob, CrossEmailsJob, CrossEmailDeliveryJob,
                        NotableEventsJob, LettersJob, LetterDeliveryJob],
    "maintenance" => [DatabasePrewarmJob, Arena::HealthCheckJob, Outbox::ProcessEventsJob, EvaluateSavedScreenersJob,
                      MarketDataFreshnessCheckJob, MarketDataQualityCheckJob, Maintenance::RetentionJob,
                      Arena::ExampleBacktestsJob, Arena::SettledValuesJob, Arena::KeptValuesJob, Arena::WinnersAndLosersJob,
                      SearchEngines::AnnouncePagesJob, AssetPeersRefreshJob, DatabaseBackupCheckJob,
                      MarketStatisticsPrewarmJob, StockPicksRaceCheckJob, HandKeptListsCheckJob, Sp500CheckJob],
    "quotes" => [RefreshLiveQuotesJob, RefreshMarketMoversJob, RefreshWeekPricesJob, CheckPriceAlertsJob,
                 CheckWatchlistMovesJob, CheckSessionAlertsJob, Arena::UpcomingTradeEmailsJob,
                 LiveQuotesCheckJob, RefreshMainMarketsJob],
    "backtests" => [Arena::BacktestJob, Arena::ExampleBacktestJob, Arena::ExitLimitStudyJob, Arena::SettingsStudyJob,
                    Arena::StockStudyJob, Arena::SettingsCheckJob, Arena::SameFallJob]
  }

  lanes.each do |queue, jobs|
    jobs.each do |job|
      it "routes #{job} to the #{queue} lane" do
        expect(job.new.queue_name).to eq(queue)
      end
    end
  end

  it "names every job of the app" do
    jobs = Rails.root.join("app/jobs").then { |root| root.glob("**/*_job.rb").map { it.relative_path_from(root).to_s } }

    expect(lanes.values.flatten.map { |job| "#{job.name.underscore}.rb" }).to match_array(jobs - ["application_job.rb"])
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
