# frozen_string_literal: true

require "rails_helper"

RSpec.describe EvaluateIndicatorAlertsJob, type: :job do
  let(:user) { create(:user, :pro) }
  let(:asset) { create(:stock) }

  # 30 steadily-rising bars — RSI(14) will be > 50 for the final data points
  def create_values(asset, count: 30)
    count.times do |i|
      create(:stock_value, asset: asset,
                           date: (count - i).days.ago.to_date,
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

      expect(alert.reload.last_triggered_at).to be > 1.minute.ago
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

  describe "concurrent execution" do
    it "does not queue a notification for an alert another run claimed after load" do
      create_values(asset)
      alert = triggering_alert
      # Stale copy simulates this run having loaded the alert before the
      # concurrent run below records its trigger.
      stale = IndicatorAlert.find(alert.id)
      alert.claim_trigger!(70.0)

      triggers_by_user = Hash.new { |h, k| h[k] = [] }
      asset_values = Assets::Value.where(asset_id: asset.id).trailing(IndicatorConfig::FULL_WINDOW)
      described_class.new.send(:evaluate_alert, stale, asset_values, triggers_by_user)

      expect(triggers_by_user).to be_empty
      expect(alert.reload.last_value).to eq(70.0)
    end
  end

  describe "per-alert error isolation" do
    it "continues processing remaining alerts after one raises" do
      create_values(asset)
      bad_alert  = triggering_alert
      good_alert = triggering_alert

      allow(Indicators::AlertEvaluatorService)
        .to receive(:call).and_call_original

      allow(Indicators::AlertEvaluatorService)
        .to receive(:call).with(hash_including(alert: bad_alert))
        .and_raise(StandardError, "simulated failure")

      expect { described_class.perform_now }.not_to raise_error
      expect(good_alert.reload.last_triggered_at).to be_present
    end
  end

  describe "Sentry reporting" do
    before do
      # sentry-rails' ActiveJob wrapper would call the unconfigured Sentry client once initialized? is stubbed.
      # It also wraps the mail job deliver_later enqueues; RSpec can't stub it on ActiveJob::Base (prepended module).
      [described_class, ActionMailer::MailDeliveryJob].each do |job_class|
        allow_any_instance_of(job_class).to receive(:already_supported_by_sentry_integration?).and_return(true)
      end
      allow(Sentry).to receive(:initialized?).and_return(true)
      allow(Sentry).to receive(:capture_exception)
      create_values(asset)
    end

    context "one alert's evaluation raises" do
      let(:other_user) { create(:user, :pro) }
      let!(:bad_alert) { triggering_alert }
      let!(:good_alert) { triggering_alert(user: other_user) }
      let(:failure) { StandardError.new("simulated failure") }

      before do
        allow(Indicators::AlertEvaluatorService).to receive(:call).and_call_original
        allow(Indicators::AlertEvaluatorService).to receive(:call).with(hash_including(alert: bad_alert))
                                                                  .and_raise(failure)
      end

      it "reports the exception with the alert and asset ids" do
        described_class.perform_now

        expect(Sentry).to have_received(:capture_exception).once.with(
          failure, extra: { indicator_alert_id: bad_alert.id, asset_id: asset.id }
        )
      end

      it "still logs the failure" do
        allow(Rails.logger).to receive(:error)

        described_class.perform_now

        expect(Rails.logger).to have_received(:error)
          .with("IndicatorAlert##{bad_alert.id} evaluation failed: simulated failure")
      end

      it "still evaluates the other alert and emails its owner" do
        expect { described_class.perform_now }
          .to have_enqueued_mail(IndicatorAlertMailer, :triggered).once
          .with(other_user, [{ alert: good_alert, value: kind_of(Numeric) }])

        expect(good_alert.reload.last_triggered_at).to be_present
      end
    end

    context "every alert evaluates cleanly" do
      it "reports nothing and emails the alert's owner" do
        triggering_alert

        expect { described_class.perform_now }
          .to have_enqueued_mail(IndicatorAlertMailer, :triggered).once

        expect(Sentry).not_to have_received(:capture_exception)
      end
    end
  end
end
