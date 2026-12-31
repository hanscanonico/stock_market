# frozen_string_literal: true

require "rails_helper"

RSpec.describe EvaluateIndicatorAlertsJob do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user, :pro) }
  let(:asset) { create(:stock) }

  # 30 steadily-rising bars — RSI(14) will be > 50 for the final data points
  def create_values(asset, count: 30, last_day: Date.yesterday)
    count.times do |i|
      create(:stock_value, asset: asset,
                           date: last_day - (count - 1 - i),
                           close: 50.0 + i,
                           open: 49.5 + i,
                           high: 51.0 + i,
                           low: 49.0 + i)
    end
  end

  # An RSI(14) is_above 0 alert — always triggers on a rising series
  def triggering_alert(**overrides)
    create(:indicator_alert, user: user, asset: asset,
                             indicator_kind: "rsi", period: 14, output: "value",
                             comparator: "is_above", threshold: 0.0,
                             **overrides)
  end

  describe "cooldown gating" do
    let(:now) { Time.zone.local(2026, 12, 14, 7, 0, 5) }

    before { travel_to(now) }

    it "skips an alert still within its cooldown window" do
      create_values(asset)
      alert = triggering_alert(last_triggered_at: 1.hour.ago, cooldown_hours: 24)

      expect { described_class.perform_now }
        .not_to(change { alert.reload.last_triggered_at })
    end

    it "evaluates an alert whose cooldown has expired" do
      create_values(asset)
      alert = triggering_alert(last_triggered_at: 25.hours.ago, cooldown_hours: 24)

      described_class.perform_now

      expect(alert.reload.last_triggered_at).to eq(now)
    end
  end

  it "doesn't fire for a company whose takeover has closed" do
    create_values(asset)
    triggering_alert
    takeover = AssetTakeover.new(symbol: asset.symbol, closed_on: Date.yesterday, cash_per_share: 80.to_d)
    stub_const("AssetTakeover::REGISTRY", { asset.symbol => takeover })

    expect { described_class.perform_now }.not_to have_enqueued_mail(IndicatorAlertMailer, :triggered)
  end

  describe "an instrument without new prices, as in an outage" do
    let(:asset) { create(:stock, symbol: "AAPL") }

    it "doesn't fire on a last bar older than 10 days, and keeps the alert for the next one", :aggregate_failures do
      create_values(asset, last_day: Date.current - 11)
      alert = triggering_alert(repeat: false)

      expect { described_class.perform_now }.not_to have_enqueued_mail(IndicatorAlertMailer, :triggered)
      expect(alert.reload).to be_active

      create(:stock_value, asset: asset, date: Date.current, close: 90.0)

      expect { described_class.perform_now }.to have_enqueued_mail(IndicatorAlertMailer, :triggered)
    end

    it "still fires on a last bar 10 days old" do
      create_values(asset, last_day: Date.current - 10)
      triggering_alert

      expect { described_class.perform_now }.to have_enqueued_mail(IndicatorAlertMailer, :triggered)
    end
  end

  describe "the second run of the day, after the catch-up" do
    let(:late_owner) { create(:user, :pro) }
    let(:late_asset) { create(:crypto) }

    before do
      travel_to(Time.zone.local(2026, 12, 14, 7))
      create_values(asset)
      create_values(late_asset, last_day: Date.yesterday - 1)
      triggering_alert
      # The average of the last 5 closes is 77 until the late one makes it 80.
      triggering_alert(user: late_owner, asset: late_asset, indicator_kind: "sma", period: 5, threshold: 79)
      described_class.perform_now
      travel_to(Time.zone.local(2026, 12, 14, 10, 50))
    end

    it "emails about the close that came late, and not again about the others", :aggregate_failures do
      expect(EmailDeliveryJob).to have_been_enqueued.once
      create(:stock_value, asset: late_asset, date: Date.yesterday, close: 90.0, open: 89.5, high: 91.0, low: 89.0)

      expect { described_class.perform_now }.to have_enqueued_mail(IndicatorAlertMailer, :triggered).once.with(late_owner, anything)
    end

    it "emails nobody if no close came" do
      expect { described_class.perform_now }.not_to have_enqueued_mail(IndicatorAlertMailer, :triggered)
    end
  end

  describe "daily runs that start at different times of day" do
    def fire_then_run_again(first_run:, next_run:, cooldown_hours:)
      travel_to(first_run)
      create_values(asset)
      alert = triggering_alert(cooldown_hours: cooldown_hours)
      described_class.perform_now
      travel_to(next_run)
      create(:stock_value, asset: asset, date: Date.current, close: 90.0, open: 89.5, high: 91.0, low: 89.0)
      alert
    end

    it "fires again at the next day's run that starts a few seconds earlier" do
      fire_then_run_again(first_run: Time.zone.local(2026, 12, 14, 7, 0, 5),
                          next_run: Time.zone.local(2026, 12, 15, 7, 0, 1), cooldown_hours: 24)

      expect { described_class.perform_now }.to have_enqueued_mail(IndicatorAlertMailer, :triggered).once
    end

    it "fires again at the next day's on-time run after a run delayed by hours" do
      fire_then_run_again(first_run: Time.zone.local(2026, 12, 14, 14, 45),
                          next_run: Time.zone.local(2026, 12, 15, 7, 0, 1), cooldown_hours: 24)

      expect { described_class.perform_now }.to have_enqueued_mail(IndicatorAlertMailer, :triggered).once
    end

    it "fires again two days later at an earlier time with a 48 h cooldown" do
      fire_then_run_again(first_run: Time.zone.local(2026, 12, 14, 7, 0, 5),
                          next_run: Time.zone.local(2026, 12, 16, 7, 0, 1), cooldown_hours: 48)

      expect { described_class.perform_now }.to have_enqueued_mail(IndicatorAlertMailer, :triggered).once
    end

    it "skips the next day's run with a 48 h cooldown" do
      alert = fire_then_run_again(first_run: Time.zone.local(2026, 12, 14, 7, 0, 5),
                                  next_run: Time.zone.local(2026, 12, 15, 9, 0), cooldown_hours: 48)

      expect { described_class.perform_now }.not_to(change { alert.reload.last_triggered_at })
    end

    it "skips the next day's run with a 36 h cooldown" do
      alert = fire_then_run_again(first_run: Time.zone.local(2026, 12, 14, 7, 0, 5),
                                  next_run: Time.zone.local(2026, 12, 15, 23, 0), cooldown_hours: 36)

      expect { described_class.perform_now }.not_to(change { alert.reload.last_triggered_at })
    end
  end

  describe "one-shot deactivation" do
    it "deactivates a repeat:false alert after it triggers" do
      create_values(asset)
      alert = triggering_alert(repeat: false)

      described_class.perform_now

      expect(alert.reload.active).to be false
    end

    it "keeps a repeat:true alert active after it triggers" do
      create_values(asset)
      alert = triggering_alert

      described_class.perform_now

      expect(alert.reload.active).to be true
    end
  end

  describe "digest email grouping" do
    it "sends one email per triggering user, not one per alert" do
      create_values(asset)
      triggering_alert
      triggering_alert(repeat: false)

      expect { described_class.perform_now }
        .to have_enqueued_mail(IndicatorAlertMailer, :triggered).exactly(:once)
    end

    context "no alerts trigger" do
      it "sends no email" do
        create_values(asset)
        # RSI is never > 200
        create(:indicator_alert, user: user, asset: asset,
                                 indicator_kind: "rsi", period: 14, output: "value",
                                 comparator: "is_above", threshold: 200.0)

        expect { described_class.perform_now }
          .not_to have_enqueued_mail(IndicatorAlertMailer, :triggered)
      end
    end
  end

  describe "once per evaluated bar" do
    it "doesn't email again for the same bar once the cooldown has passed" do
      create_values(asset)
      alert = triggering_alert(cooldown_hours: 1)
      described_class.perform_now
      alert.update_columns(last_triggered_at: 2.days.ago)

      expect { described_class.perform_now }
        .not_to have_enqueued_mail(IndicatorAlertMailer, :triggered)
    end

    it "emails again on a later bar once the cooldown has passed" do
      create_values(asset)
      alert = triggering_alert(cooldown_hours: 1)
      described_class.perform_now
      alert.update_columns(last_triggered_at: 2.days.ago)
      create(:stock_value, asset: asset, date: Date.current, close: 80.0, open: 79.5, high: 81.0, low: 79.0)

      expect { described_class.perform_now }
        .to have_enqueued_mail(IndicatorAlertMailer, :triggered).once
    end
  end

  describe "an alert whose indicator fails to compute" do
    let(:other_user) { create(:user, :pro) }
    let!(:bad_alert) { triggering_alert.tap { |alert| alert.update_columns(indicator_kind: "no_such_indicator") } }
    let!(:good_alert) { triggering_alert(user: other_user) }

    before { create_values(asset) }

    it "doesn't fire it, and still emails the other alert's owner" do
      expect { described_class.perform_now }
        .to have_enqueued_mail(IndicatorAlertMailer, :triggered).once
        .with(other_user, [good_alert.id])

      expect(bad_alert.reload.last_triggered_at).to be_nil
    end
  end

  describe "an alert that can't size its window" do
    let(:other_user) { create(:user, :pro) }
    let(:third_user) { create(:user, :pro) }
    let(:other_asset) { create(:stock) }
    let!(:bad_alert) { triggering_alert(indicator_kind: "sma", period: 20) }
    let!(:good_alert) { triggering_alert(user: other_user) }
    let!(:elsewhere_alert) { triggering_alert(user: third_user, asset: other_asset) }

    before do
      create_values(asset)
      create_values(other_asset)
      allow(IndicatorConfig::REGISTRY.fetch(:sma)).to receive(:rows_needed).and_raise(NoMethodError)
    end

    it "doesn't fire it, and still emails the other alerts' owners" do
      expect { described_class.perform_now }
        .to have_enqueued_mail(IndicatorAlertMailer, :triggered).twice

      expect(bad_alert.reload.last_triggered_at).to be_nil
      expect([good_alert, elsewhere_alert].map { |alert| alert.reload.last_triggered_at }).to all(be_present)
    end
  end

  describe "a database that can't be reached" do
    before do
      create_values(asset)
      triggering_alert
      allow(Assets::Value).to receive(:trailing_by_asset).and_raise(ActiveRecord::ConnectionNotEstablished)
    end

    it "fails the job so it is retried" do
      expect { described_class.perform_now }.to raise_error(ActiveRecord::ConnectionNotEstablished)
    end
  end

  describe "an alert whose value is too large to store" do
    let(:stock_owner) { create(:user, :pro) }
    let(:crypto_owner) { create(:user, :pro) }
    let(:crypto) { create(:crypto) }
    let(:dates) { (1..40).map { |i| Date.current - (40 - i).days } }
    let!(:rsi_alert) do
      create(:indicator_alert, user: stock_owner, asset: asset, indicator_kind: "rsi", period: 14,
                               output: "value", comparator: "is_below", threshold: 50)
    end
    let!(:force_alert) do
      create(:indicator_alert, user: crypto_owner, asset: crypto, indicator_kind: "force_index", period: 9,
                               output: "value", comparator: "is_below", threshold: 0)
    end

    before do
      seed_asset_values(asset, dates) { |_, i| { open: 200.0 - i, close: 200.0 - i } }
      seed_asset_values(crypto, dates) do |_, i|
        { open: 80_000.0 - (1000 * i), close: 80_000.0 - (1000 * i), volume: 48_000_000_000 }
      end
    end

    it "fires and emails both owners" do
      expect { described_class.perform_now }
        .to have_enqueued_mail(IndicatorAlertMailer, :triggered)
        .with(stock_owner, [rsi_alert.id])
        .and have_enqueued_mail(IndicatorAlertMailer, :triggered)
        .with(crypto_owner, [force_alert.id])
    end

    it "marks the oversized alert as fired with no stored value" do
      described_class.perform_now

      expect(force_alert.reload).to have_attributes(last_triggered_at: be_present, last_value: nil)
    end
  end

  describe "an alert that fails to claim" do
    let(:other_user) { create(:user, :pro) }
    let!(:bad_alert) { triggering_alert }
    let!(:good_alert) { triggering_alert(user: other_user) }
    let(:failure) { ActiveRecord::StatementInvalid.new("lock failed") }

    before do
      create_values(asset)
      allow(Sentry).to receive_messages(initialized?: true, capture_exception: :event)
      allow(Indicators::ConditionEvaluationService).to receive(:answers).and_wrap_original do |original, pairs|
        loaded = pairs.map(&:first).find { |alert| alert == bad_alert }
        allow(loaded).to receive(:claim_trigger!).and_raise(failure)
        original.call(pairs)
      end
    end

    it "still fires and emails the other alerts" do
      expect { described_class.perform_now }
        .to have_enqueued_mail(IndicatorAlertMailer, :triggered).once
        .with(other_user, [good_alert.id])
                                                                .and have_enqueued_job(PushAlertsJob).once.with(other_user, [good_alert.id], kind: "indicator")
    end

    it "tells nobody of that alert" do
      expect { described_class.perform_now }
        .to have_enqueued_mail(IndicatorAlertMailer, :triggered).once.and have_enqueued_job(PushAlertsJob).once
    end

    it "reports the error to Sentry" do
      described_class.perform_now

      expect(Sentry).to have_received(:capture_exception).with(failure, extra: { indicator_alert_id: bad_alert.id })
    end
  end
end
