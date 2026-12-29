# frozen_string_literal: true

require "rails_helper"
require "fugit"

# A wrong argument shape in config/recurring.yml fails silently in production. SolidQueue passes a trailing
# hash as kwargs (RecurringTask#arguments_with_kwargs), so each entry is one hash matching #perform.
RSpec.describe "Daily asset update schedule" do
  let(:schedule) do
    ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/recurring.yml"))
                                    .deep_symbolize_keys
                                    .fetch(:production)
  end

  let(:entries) { schedule.select { |_key, options| options[:class] == "DailyAssetUpdateJob" } }

  let(:defined_symbols) do
    Asset::CATEGORIES.map { |category| { symbol: "SYM-#{category}", name: category.titleize, category: category } }
  end

  before do
    allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)
    allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
    allow(Asset).to receive(:all_defined_symbols).and_return(defined_symbols)
  end

  it "schedules one entry per asset category" do
    categories = entries.each_value.map { |options| options[:args].first[:category] }

    expect(categories).to match_array(Asset::CATEGORIES)
  end

  it "passes a single hash of the keyword arguments the job accepts" do
    entries.each_value do |options|
      expect(options[:args].size).to eq(1)
      expect(options[:args].first.keys).to match_array(%i[locale category only_synced])
      expect(options[:args].first[:only_synced]).to be(false)
    end
  end

  describe "timing" do
    def start_of(options)
      Fugit::Cron.parse(options[:schedule]).next_time(Time.utc(2026, 11, 21)).to_utc_time
    end

    it "starts each category on its own minute" do
      starts = entries.each_value.map { |options| start_of(options) }

      expect(starts.uniq.size).to eq(entries.size)
    end

    it "waits for Yahoo's previous session and finishes before the morning jobs read it" do
      first_reader = schedule.values_at(:market_data_quality_check, :evaluate_indicator_alerts).map { |options| start_of(options) }.min

      entries.each do |key, options|
        expect(start_of(options)).to be_between(Time.utc(2026, 11, 21, 3), first_reader - 30.minutes), key.to_s
      end
    end

    it "waits for the winter close of the futures session to sync commodities" do
      commodity = entries.values.find { |options| options[:args].first[:category] == "commodity" }

      expect(start_of(commodity)).to be > Time.utc(2026, 11, 21, 4, 59)
    end

    it "catches up after Yahoo's late publications, with the arguments the job accepts" do
      catch_up = schedule.fetch(:catch_up_asset_update)

      expect([catch_up[:class], catch_up[:args]]).to eq(["CatchUpAssetUpdateJob", [{ locale: "fr" }]])
      expect(start_of(catch_up)).to be > Time.utc(2026, 11, 21, 10)
    end

    it "checks the alerts in the morning, without waiting for the catch-up" do
      morning, catch_up = schedule.values_at(:evaluate_indicator_alerts, :catch_up_asset_update)

      expect(morning[:class]).to eq("EvaluateIndicatorAlertsJob")
      expect(start_of(morning)).to be < start_of(catch_up)
    end

    it "checks the alerts again once the catch-up has brought the last closes" do
      catch_up, again = schedule.values_at(:catch_up_asset_update, :evaluate_indicator_alerts_after_catch_up)

      expect(again[:class]).to eq("EvaluateIndicatorAlertsJob")
      expect(start_of(again)).to be_between(start_of(catch_up) + 15.minutes, Time.utc(2026, 11, 21, 13))
    end

    it "runs the saved searches, once a day, after the catch-up has brought the last closes" do
      catch_up = start_of(schedule.fetch(:catch_up_asset_update))
      screens = schedule.values.select { |options| options[:class] == "EvaluateSavedScreenersJob" }

      expect(screens.map { |options| start_of(options) })
        .to contain_exactly(be_between(catch_up + 15.minutes, Time.utc(2026, 11, 21, 13)))
    end

    it "runs the Arena once the catch-up has brought the last closes, then checks it" do
      catch_up, arena, health_check = schedule.values_at(:catch_up_asset_update, :alpha_arena_daily, :alpha_arena_health_check)
                                              .map { |options| start_of(options) }

      expect(arena).to be_between(catch_up + 15.minutes, Time.utc(2026, 11, 21, 13))
      expect(health_check).to be > arena + 15.minutes
    end
  end

  it "collects every defined symbol of the scheduled category" do
    entries.each_value do |options|
      category = options[:args].first[:category]

      expect { DailyAssetUpdateJob.perform_now(**options[:args].first) }
        .to have_enqueued_job(AssetSyncJob)
        .with("SYM-#{category}", category.titleize, category, "fr", run_id: kind_of(Integer), history: :reread)
        .exactly(1).times
    end
  end
end
