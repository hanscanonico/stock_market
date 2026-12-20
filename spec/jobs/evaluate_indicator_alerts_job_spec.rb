# frozen_string_literal: true

require "rails_helper"

RSpec.describe EvaluateIndicatorAlertsJob do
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
        .with(other_user, [{ alert: good_alert, value: kind_of(Numeric) }])

      expect(bad_alert.reload.last_triggered_at).to be_nil
    end
  end
end
