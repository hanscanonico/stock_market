# frozen_string_literal: true

require "rails_helper"

RSpec.describe EvaluateSavedScreenersJob do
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
    it "records a match row on the evaluated bar and stamps the run" do
      create_values(asset)
      screener = matching_screener

      described_class.perform_now

      match = screener.matches.sole
      expect(match.asset).to eq(asset)
      expect(match.first_matched_on).to eq(Date.yesterday)
      expect(match.last_matched_on).to eq(Date.yesterday)
      expect(screener.reload.last_run_at).to be_present
      expect(screener.last_match_count).to eq(1)
    end

    it "emails the owner the new matches" do
      create_values(asset)
      matching_screener

      expect { described_class.perform_now }
        .to have_enqueued_mail(SavedScreenerMailer, :new_matches).exactly(:once)
    end

    it "does not re-notify an asset that matched on the same bar" do
      create_values(asset)
      screener = matching_screener
      create(:saved_screener_match, saved_screener: screener, asset: asset,
                                    first_matched_on: 10.days.ago.to_date,
                                    last_matched_on: Date.yesterday)

      expect { described_class.perform_now }
        .not_to have_enqueued_mail(SavedScreenerMailer, :new_matches)
      expect(screener.matches.sole.last_matched_on).to eq(Date.yesterday)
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
      expect(match.last_matched_on).to eq(Date.yesterday)
    end

    it "does not re-notify an asset absent for less than the cooldown" do
      create_values(asset)
      screener = matching_screener
      create(:saved_screener_match, saved_screener: screener, asset: asset,
                                    first_matched_on: 30.days.ago.to_date,
                                    last_matched_on: 3.days.ago.to_date)

      expect { described_class.perform_now }
        .not_to have_enqueued_mail(SavedScreenerMailer, :new_matches)
      expect(screener.matches.sole.last_matched_on).to eq(Date.yesterday)
    end
  end

  describe "what the last run found" do
    it "leaves out what only an earlier run found" do
      create_values(asset)
      screener = matching_screener(last_matched_asset_ids: [create(:stock).id])
      create(:saved_screener_match, saved_screener: screener, asset: create(:stock), last_matched_on: 3.days.ago.to_date)

      described_class.perform_now
      expect(screener.reload).to have_attributes(last_match_count: 1, last_matched_asset_ids: [asset.id])
    end
  end

  describe "the order of what the last run found" do
    it "is that of the symbols" do
      last, first = %w[ZZZ AAA].map { |symbol| create(:stock, symbol: symbol).tap { |stock| create_values(stock) } }
      screener = matching_screener

      described_class.perform_now
      expect(screener.reload.last_matched_asset_ids).to eq([first.id, last.id])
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

  describe "screens of a watchlist" do
    it "emails each owner about their own assets only", :aggregate_failures do
      other_asset = create(:stock)
      [asset, other_asset].each { |stock| create_values(stock) }
      mine, theirs = [asset, other_asset].map do |stock|
        matching_screener(user: create(:user, :pro), category: "watchlist").tap do |screener|
          create(:watchlist_item, user: screener.user, asset: stock)
        end
      end

      expect { described_class.perform_now }.to have_enqueued_mail(SavedScreenerMailer, :new_matches).exactly(:twice)
      expect(mine.matches.map(&:asset)).to eq([asset])
      expect(theirs.matches.map(&:asset)).to eq([other_asset])
    end

    it "stamps the run and sends nothing for an empty list", :aggregate_failures do
      create_values(asset)
      screener = matching_screener(category: "watchlist")

      expect { described_class.perform_now }.not_to have_enqueued_mail(SavedScreenerMailer, :new_matches)
      expect(screener.reload).to have_attributes(last_match_count: 0, last_matched_asset_ids: [], last_run_at: be_present)
    end
  end

  describe "a screen its owner deletes during the run" do
    it "costs nobody else their email, and is reported once", :aggregate_failures do
      create_values(asset)
      kept, deleted, other_kept = [1, 2, 3].map { |rsi| matching_screener(user: create(:user, :pro), threshold: rsi) }
      allow(Indicators::ScreenerScanService).to receive(:call).and_wrap_original do |scan, **options|
        scan.call(**options).tap { deleted.delete if options[:criteria] == deleted }
      end
      allow(Sentry).to receive_messages(initialized?: true, capture_exception: nil)

      expect { described_class.perform_now }.to have_enqueued_mail(SavedScreenerMailer, :new_matches).exactly(:twice)
      expect([kept, other_kept].map { |screener| screener.matches.count }).to eq([1, 1])
      expect(Sentry).to have_received(:capture_exception)
        .with(ActiveRecord::InvalidForeignKey, extra: { saved_screener_id: deleted.id }).once
    end
  end

  describe "retry safety" do
    it "skips a screener already stamped today" do
      create_values(asset)
      matching_screener(last_run_at: Time.current.beginning_of_day)

      allow(Indicators::ScreenerScanService).to receive(:call).and_call_original

      expect { described_class.perform_now }
        .not_to have_enqueued_mail(SavedScreenerMailer, :new_matches)
      expect(Indicators::ScreenerScanService).not_to have_received(:call)
    end

    it "processes a screener last stamped before today" do
      create_values(asset)
      matching_screener(last_run_at: Time.current.beginning_of_day - 1.second)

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

  describe "what the email says" do
    def assets_emailed_by_screen
      ActionMailer::Base.deliveries = []
      perform_enqueued_jobs { described_class.perform_now }
      ActionMailer::Base.deliveries.sole.text_part.decoded.scan(/on “(.+?)”(.*?)(?=on “|\z)/m)
                        .to_h { |screen, rows| [screen, rows.scan(/^- (\S+)/).flatten] }
    end

    it "covers all of a user's screens in one email" do
      create_values(asset)
      screener = matching_screener(name: "First screen")
      matching_screener(user: screener.user, comparator: "is_below", threshold: 200.0, name: "Second screen")

      expect(assets_emailed_by_screen).to eq("First screen" => [asset.symbol], "Second screen" => [asset.symbol])
    end

    it "leaves out an asset that had already matched" do
      known = create(:stock)
      [asset, known].each { |stock| create_values(stock) }
      screener = matching_screener(name: "One screen")
      create(:saved_screener_match, saved_screener: screener, asset: known, last_matched_on: Date.yesterday)

      expect(assets_emailed_by_screen).to eq("One screen" => [asset.symbol])
    end
  end

  describe "a screen whose indicator fails to compute" do
    it "records no match for it and still runs the other screens" do
      create_values(asset)
      bad = matching_screener.tap { |screener| screener.update_columns(indicator_kind: "no_such_indicator") }
      good = matching_screener(user: create(:user, :pro))

      expect { described_class.perform_now }.not_to raise_error
      expect(good.matches.sole.asset).to eq(asset)
      expect(bad.reload.last_match_count).to eq(0)
    end
  end

  describe "a screen that can't size its window" do
    let!(:bad) { matching_screener(indicator_kind: "sma", period: 20, last_run_at: 2.days.ago, last_match_count: 1) }
    let!(:good) { matching_screener(user: create(:user, :pro)) }
    let!(:kept_match) do
      create(:saved_screener_match, saved_screener: bad, asset: asset, first_matched_on: 3.days.ago.to_date,
                                    last_matched_on: 2.days.ago.to_date)
    end

    before do
      create_values(asset)
      allow(Sentry).to receive_messages(initialized?: true, capture_exception: :event)
      allow(IndicatorConfig::REGISTRY.fetch(:sma)).to receive(:rows_needed).and_raise(NoMethodError)
    end

    it "still runs the other screens" do
      described_class.perform_now

      expect(good.matches.sole.asset).to eq(asset)
      expect(good.reload.last_run_at).to be_present
    end

    it "leaves its last run and its matches as they were, so the next run tries it again" do
      expect { described_class.perform_now }
        .not_to(change { bad.reload.attributes.slice("last_run_at", "last_match_count") })
      expect(bad.matches).to contain_exactly(kept_match)
    end

    it "reports the error once", :aggregate_failures do
      described_class.perform_now

      error = kind_of(Indicators::ScreenerScanService::UnreadableCriteriaError)
      expect(Sentry).to have_received(:capture_exception).once
      expect(Sentry).to have_received(:capture_exception).with(error, extra: { saved_screener_ids: [bad.id] })
    end
  end

  describe "a database that can't be reached" do
    before do
      create_values(asset)
      matching_screener
      allow(Assets::Value).to receive(:trailing_by_asset).and_raise(ActiveRecord::ConnectionNotEstablished)
    end

    it "fails the job so it is retried" do
      expect { described_class.perform_now }.to raise_error(ActiveRecord::ConnectionNotEstablished)
    end
  end
end
