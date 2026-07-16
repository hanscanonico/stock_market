# frozen_string_literal: true

require "rails_helper"

RSpec.describe EvaluateSavedScreenersJob, type: :job do
  let(:asset) { create(:stock) }

  # 30 steadily-rising bars — RSI(14) will be > 0 for the final data points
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

  # An RSI(14) is_above 0 screen — every asset with data matches
  def matching_screener(**overrides)
    create(:saved_screener, :notifying,
           indicator_kind: "rsi", period: 14, output: "value",
           comparator: "is_above", threshold: 0.0, category: "stock",
           **overrides)
  end

  describe "matching and snapshotting" do
    it "records a match row and stamps the run" do
      create_values(asset)
      screener = matching_screener

      described_class.perform_now

      match = screener.matches.sole
      expect(match.asset).to eq(asset)
      expect(match.first_matched_on).to eq(Date.current)
      expect(match.last_matched_on).to eq(Date.current)
      expect(screener.reload.last_run_at).to be_present
      expect(screener.last_match_count).to eq(1)
    end

    it "emails the owner the new matches" do
      create_values(asset)
      matching_screener

      expect { described_class.perform_now }
        .to have_enqueued_mail(SavedScreenerMailer, :new_matches).exactly(:once)
    end

    it "does not re-notify an asset that matched yesterday" do
      create_values(asset)
      screener = matching_screener
      create(:saved_screener_match, saved_screener: screener, asset: asset,
                                    first_matched_on: 10.days.ago.to_date,
                                    last_matched_on: Date.yesterday)

      expect { described_class.perform_now }
        .not_to have_enqueued_mail(SavedScreenerMailer, :new_matches)
      expect(screener.matches.sole.last_matched_on).to eq(Date.current)
    end

    it "re-notifies an asset that re-enters after the cooldown" do
      create_values(asset)
      screener = matching_screener
      create(:saved_screener_match, saved_screener: screener, asset: asset,
                                    first_matched_on: 30.days.ago.to_date,
                                    last_matched_on: 8.days.ago.to_date)

      expect { described_class.perform_now }
        .to have_enqueued_mail(SavedScreenerMailer, :new_matches).exactly(:once)

      match = screener.matches.sole
      expect(match.first_matched_on).to eq(30.days.ago.to_date)
      expect(match.last_matched_on).to eq(Date.current)
    end

    it "does not re-notify an asset absent for less than the cooldown" do
      create_values(asset)
      screener = matching_screener
      create(:saved_screener_match, saved_screener: screener, asset: asset,
                                    first_matched_on: 30.days.ago.to_date,
                                    last_matched_on: 3.days.ago.to_date)

      expect { described_class.perform_now }
        .not_to have_enqueued_mail(SavedScreenerMailer, :new_matches)
      expect(screener.matches.sole.last_matched_on).to eq(Date.current)
    end
  end

  describe "fingerprint grouping" do
    it "scans once for identical screens saved by different users" do
      create_values(asset)
      matching_screener
      matching_screener(user: create(:user, :pro))

      allow(Indicators::ScreenerScanService).to receive(:call).and_call_original

      expect { described_class.perform_now }
        .to have_enqueued_mail(SavedScreenerMailer, :new_matches).exactly(:twice)
      expect(Indicators::ScreenerScanService).to have_received(:call).once
    end
  end

  describe "retry safety" do
    it "skips a screener already stamped today" do
      create_values(asset)
      matching_screener(last_run_at: 1.hour.ago)

      allow(Indicators::ScreenerScanService).to receive(:call).and_call_original

      expect { described_class.perform_now }
        .not_to have_enqueued_mail(SavedScreenerMailer, :new_matches)
      expect(Indicators::ScreenerScanService).not_to have_received(:call)
    end

    it "processes a screener last stamped before today" do
      create_values(asset)
      matching_screener(last_run_at: 1.day.ago)

      expect { described_class.perform_now }
        .to have_enqueued_mail(SavedScreenerMailer, :new_matches).exactly(:once)
    end
  end

  describe "notification gating" do
    it "skips inactive screeners entirely" do
      create_values(asset)
      screener = matching_screener(active: false)

      described_class.perform_now

      expect(screener.reload.last_run_at).to be_nil
      expect(screener.matches).to be_empty
    end

    it "snapshots but does not email a muted screener" do
      create_values(asset)
      screener = matching_screener(notify: false)

      expect { described_class.perform_now }
        .not_to have_enqueued_mail(SavedScreenerMailer, :new_matches)
      expect(screener.matches.sole.asset).to eq(asset)
    end

    it "does not email a free user even if notify survived a downgrade" do
      create_values(asset)
      screener = matching_screener
      screener.user.update!(plan: "free")

      expect { described_class.perform_now }
        .not_to have_enqueued_mail(SavedScreenerMailer, :new_matches)
      expect(screener.matches.sole.asset).to eq(asset)
    end
  end

  describe "per-user batching" do
    it "sends one email covering all of a user's screens" do
      create_values(asset)
      screener = matching_screener
      matching_screener(user: screener.user, comparator: "is_below", threshold: 200.0,
                        name: "Second screen")

      expect { described_class.perform_now }
        .to have_enqueued_mail(SavedScreenerMailer, :new_matches).exactly(:once)
    end
  end

  describe "per-screener error isolation" do
    it "continues processing after one scan raises" do
      create_values(asset)
      bad = matching_screener(category: "crypto")
      good = matching_screener

      allow(Indicators::ScreenerScanService).to receive(:call).and_call_original
      allow(Indicators::ScreenerScanService)
        .to receive(:call).with(hash_including(criteria: bad))
        .and_raise(StandardError, "simulated failure")

      expect { described_class.perform_now }.not_to raise_error
      expect(good.reload.last_run_at).to be_present
      expect(bad.reload.last_run_at).to be_nil
    end
  end
end
