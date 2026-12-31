# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::BacktestCreationService do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:params) do
    { strategy_key: "momentum_5d", horizon: "week", starts_on: "2025-03-03", ends_on: "2025-03-28",
      config: { "top_n" => "2", "lookback" => "5" } }
  end

  before do
    dates = (Date.new(2025, 1, 6)..Date.new(2025, 3, 28)).reject { |date| date.saturday? || date.sunday? }
    3.times { |n| seed_asset_values(create(:stock, symbol: "S#{n}"), dates) }
  end

  it "queues a run with the clamped settings and the prices it will see" do
    backtest = nil
    expect { backtest = described_class.call(user: user, params: params) }
      .to have_enqueued_job(Arena::BacktestJob)

    expect(backtest).to be_persisted
    expect(backtest).to have_attributes(status: "queued", data_through: Date.new(2025, 3, 28),
                                        config: { "top_n" => 2, "lookback" => 5, "frictionless" => false })
  end

  context "when the end date is left out" do
    it "ends at the newest bar" do
      backtest = described_class.call(user: user, params: params.except(:ends_on))

      expect(backtest.ends_on).to eq(Date.new(2025, 3, 28))
    end
  end

  context "with an earlier run of the same settings over the same prices" do
    it "opens that run instead of queuing another" do
      earlier = described_class.call(user: user, params: params)
      earlier.update!(status: "succeeded")

      again = nil
      expect { again = described_class.call(user: user, params: params) }.not_to have_enqueued_job
      expect(again).to eq(earlier)
      expect(again).not_to be_previously_new_record
    end

    it "queues a new run once newer prices exist" do
      described_class.call(user: user, params: params).update!(status: "succeeded")
      create(:stock_value, asset: Asset.find_by(symbol: "S0"), date: Date.new(2025, 3, 31))

      expect(described_class.call(user: user, params: params.merge(ends_on: "2025-03-31"))).to be_previously_new_record
    end
  end

  it "starts the run a moment later, once its page can hear it finish" do
    freeze_time do
      expect { described_class.call(user: user, params: params) }
        .to have_enqueued_job(Arena::BacktestJob).at(3.seconds.from_now)
    end
  end

  it "ends a category strategy at its own universe's newest bar, not a weekend crypto bar" do
    weekdays = (Date.new(2025, 1, 6)..Date.new(2025, 3, 28)).reject { |date| date.saturday? || date.sunday? }
    2.times { |n| seed_asset_values(create(:asset, symbol: "C#{n}=F", assetable: build(:assets_commodity)), weekdays) }
    seed_asset_values(create(:crypto, symbol: "COIN-USD"), [Date.new(2025, 3, 29), Date.new(2025, 3, 30)])

    backtest = described_class.call(user: user, params: params.except(:ends_on)
                                                              .merge(strategy_key: "goldbug", config: { "top_n" => "2" }))

    expect(backtest).to have_attributes(ends_on: Date.new(2025, 3, 28), data_through: Date.new(2025, 3, 28),
                                        through_latest: true)
  end

  context "with a window that ends in the past" do
    it "keeps its end and does not follow the newest bar" do
      backtest = described_class.call(user: user, params: params.merge(ends_on: "2025-03-21"))

      expect(backtest).to have_attributes(ends_on: Date.new(2025, 3, 21), through_latest: false)
    end
  end

  context "with a run still in progress" do
    it "refuses a second one" do
      described_class.call(user: user, params: params)

      second = described_class.call(user: user, params: params.merge(horizon: "two_weeks"))

      expect(second).not_to be_persisted
      expect(second.errors[:base]).to include(/already have a test running/)
    end

    context "with a worker that died mid-run" do
      it "stops blocking once the run has stalled" do
        described_class.call(user: user, params: params).update_columns(status: "running", started_at: 4.hours.ago)

        expect(described_class.call(user: user, params: params.merge(horizon: "two_weeks"))).to be_persisted
      end
    end
  end

  context "with the day's runs used up" do
    it "refuses another" do
      create_list(:arena_backtest, Entitlement::FREE_DAILY_BACKTESTS, user: user, status: "succeeded")

      refused = described_class.call(user: user, params: params)

      expect(refused.errors[:base]).to include(/at most #{Entitlement::FREE_DAILY_BACKTESTS} tests in 24 hours/o)
    end

    it "lets a pro user run as many as they like, one at a time", :aggregate_failures do
      user.update!(plan: "pro")
      3.times { create_list(:arena_backtest, 8, user: user, status: "succeeded") }

      expect(described_class.call(user: user, params: params)).to be_persisted
      waiting = described_class.call(user: user, params: params.merge(horizon: "two_weeks"))
      expect(waiting.errors[:base]).to eq(["You already have a test running. Wait for it to finish."])
    end
  end

  describe "the event for reaching the daily limit" do
    let(:user) { create(:user, analytics_consented_at: 1.day.ago) }
    let(:reported) do
      enqueued_jobs.select { |job| job["job_class"] == "FunnelEventJob" }
                   .map { |job| ActiveJob::Arguments.deserialize(job["arguments"]).first }
    end

    before { allow(PosthogSettings).to receive(:key).and_return("phc_test") }

    it "is sent with the limit in force and the refused test", :aggregate_failures do
      create_list(:arena_backtest, Entitlement::FREE_DAILY_BACKTESTS, user: user, status: "succeeded")

      described_class.call(user: user, params: params)

      expect(reported.pluck(:event)).to eq(["backtest_limit_reached"])
      expect(reported.first[:properties].symbolize_keys)
        .to include(limit: Entitlement::FREE_DAILY_BACKTESTS, plan: "free", strategy_key: "momentum_5d", horizon: "week")
    end

    it "is not sent for the last run allowed" do
      create_list(:arena_backtest, Entitlement::FREE_DAILY_BACKTESTS - 1, user: user, status: "succeeded")

      expect(described_class.call(user: user, params: params)).to be_persisted
      expect(reported).to be_empty
    end

    it "is not sent for a run refused because another is in progress" do
      described_class.call(user: user, params: params)

      expect(described_class.call(user: user, params: params.merge(horizon: "two_weeks"))).not_to be_persisted
      expect(reported).to be_empty
    end
  end

  context "with a window that cannot settle one round" do
    it "refuses it" do
      refused = described_class.call(user: user, params: params.merge(ends_on: "2025-03-07"))

      expect(refused.errors[:ends_on]).to include(/at least one full round/)
    end
  end

  context "with a start before the universe has enough history" do
    it "refuses it, naming the earliest start" do
      refused = described_class.call(user: user, params: params.merge(starts_on: "2025-01-06"))

      expect(refused.errors[:starts_on]).to include(/enough history from/)
    end
  end

  context "with more holdings than the universe ever offers" do
    it "refuses it and asks for fewer holdings" do
      refused = described_class.call(user: user, params: params.merge(config: { "top_n" => "5" }))

      expect(refused.errors[:base]).to include(/enough history to hold 5 positions/)
    end
  end

  context "with a strategy decided day by day, by Claude or by the user's assistant" do
    it "refuses it" do
      refused = %w[claude_opus assistant_picks].map { |key| described_class.call(user: user, params: params.merge(strategy_key: key)) }

      expect(refused.map { |backtest| backtest.errors[:strategy_key] }).to all(be_present)
    end
  end

  context "with the last years kept for the end" do
    let(:kept_params) { params.merge(starts_on: "2021-02-01", keep_years: "1") }

    before do
      dates = (Date.new(2020, 6, 1)..Date.new(2025, 3, 28)).select(&:on_weekday?)
      2.times { |n| seed_asset_values(create(:stock, symbol: "L#{n}"), dates) }
    end

    def kept = described_class.call(user: user, params: kept_params).tap { |test| test.update!(status: "succeeded") }

    it "stops that many years before the end asked for, and keeps the rest", :aggregate_failures do
      test = kept

      expect(test).to have_attributes(starts_on: Date.new(2021, 2, 1), ends_on: Date.new(2022, 3, 28), kept_until: Date.new(2025, 3, 28),
                                      through_latest: false, data_through: Date.new(2022, 3, 28))
      expect(test.fingerprint).to eq(Arena::Backtest.fingerprint_for(**test.attributes.symbolize_keys.slice(:strategy_key, :horizon, :config, :starts_on, :ends_on, :data_through)))
    end

    it "keeps them apart from a run of the same years that kept none" do
      test = kept

      expect(described_class.call(user: user, params: kept_params.merge(keep_years: "0", ends_on: "2022-03-28"))).not_to eq(test)
    end

    it "refuses a test too short to leave a year before them" do
      refused = described_class.call(user: user, params: kept_params.merge(starts_on: "2021-06-01"))

      expect(refused.errors.full_messages).to eq(["Too short to keep the last 3 years for the end: start at least a year before them."])
    end

    it "runs the same rules on them once, beyond the daily limit, but not beside another run", :aggregate_failures do
      test = kept
      create_list(:arena_backtest, Entitlement::FREE_DAILY_BACKTESTS, :succeeded, user: user)
      expect(described_class.call(user: user, params: params.merge(ends_on: "2025-03-21")).errors.full_messages.join).to include("at most 10 tests")

      shown = described_class.call(user: user, params: {}, kept_for: test)
      expect(shown).to have_attributes(kept_for: test, strategy_key: test.strategy_key, horizon: test.horizon, config: test.config,
                                       starts_on: Date.new(2022, 3, 29), ends_on: Date.new(2025, 3, 28), kept_until: nil)
      expect(described_class.call(user: user, params: {}, kept_for: test)).to eq(shown)

      expect(described_class.call(user: user, params: params.merge(ends_on: "2025-03-21")).errors.full_messages).to eq(["You already have a test running. Wait for it to finish."])
      shown.update!(status: "succeeded")
      expect(Entitlement.daily_backtest_quota_left?(user)).to be(false)
      another = create(:arena_backtest, :succeeded, user: user, starts_on: Date.new(2021, 2, 1), ends_on: Date.new(2022, 3, 28), kept_until: Date.new(2025, 3, 28))
      expect(described_class.call(user: user, params: {}, kept_for: another)).to be_persisted
    end
  end
end
