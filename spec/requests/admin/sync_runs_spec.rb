# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin sync runs" do
  include ActiveSupport::Testing::TimeHelpers

  before { sign_in create(:user, role: "admin") }

  it "names a run for a category that no longer exists instead of showing a missing translation" do
    create(:asset_sync_run, :completed, category: "bond")

    get admin_sync_runs_path

    expect(response.body).to include("Bond")
    expect(response.body).not_to include("translation missing")
  end

  it "says in words where a run and each of its assets stand, in the reader's language", :aggregate_failures do
    run = create(:asset_sync_run, :completed)
    create(:asset_sync_attempt, run: run)
    create(:asset_sync_attempt, :failed, run: run)

    get admin_sync_run_path(run)
    expect(response.parsed_body.css(".badge").map(&:text)).to contain_exactly("Completed", "Succeeded", "Failed")
    sign_in create(:user, role: "admin", locale: "fr")
    get admin_sync_runs_path
    expect(response.parsed_body.css(".badge").map(&:text)).to eq(["Terminée"])
  end

  describe "the figure of recent failures" do
    let(:card) do
      get admin_sync_runs_path
      response.parsed_body.css(".card").find { |element| element.text.include?("Recent failures") }
    end
    let(:figure) { card.at_css(".text-3xl") }

    before { freeze_time }

    it "counts every failure of the last 24 hours, more than the list shows", :aggregate_failures do
      stub_const("Admin::SyncRuns::IndexPage::RECENT_FAILURES_LIMIT", 2)
      create_list(:asset_sync_attempt, 3, :failed, created_at: 24.hours.ago + 1.minute)
      create(:asset_sync_attempt, created_at: 1.hour.ago)

      expect(card.text.squish).to eq("Recent failures 3 in the last 24h")
      expect(figure[:class]).to include("text-error")
      expect(response.parsed_body.css(".admin-card-list .text-error").size).to eq(2)
    end

    it "leaves older failures to the list", :aggregate_failures do
      create(:asset_sync_attempt, :failed, symbol: "OLDFAIL", created_at: 24.hours.ago - 1.minute)

      expect(figure.text).to eq("0")
      expect(figure[:class]).not_to include("text-error")
      expect(response.body).to include("OLDFAIL")
    end
  end
end
