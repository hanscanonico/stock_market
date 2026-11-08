# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetSyncAttempt do
  describe ".tallies_by_price_source" do
    it "counts each source's attempts and failures, leaving out attempts that name none" do
      run = create(:asset_sync_run)
      create_list(:asset_sync_attempt, 2, run: run, price_source: "yahoo")
      create(:asset_sync_attempt, :failed, run: run, price_source: "yahoo")
      create(:asset_sync_attempt, run: run, price_source: "yfinance")
      create(:asset_sync_attempt, :failed, run: run)

      expect(run.attempts.tallies_by_price_source)
        .to eq("yahoo" => { total: 3, failed: 1 }, "yfinance" => { total: 1, failed: 0 })
    end
  end
end
