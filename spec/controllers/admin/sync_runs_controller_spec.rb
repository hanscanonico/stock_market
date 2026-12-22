# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::SyncRunsController do
  render_views

  describe "when user is not logged in" do
    it "redirects GET #index to sign in" do
      get :index
      expect(response).to redirect_to(new_user_session_path)
    end
  end

  describe "when user is a regular user" do
    before { sign_in create(:user, role: "user") }

    it "redirects GET #index to root with an alert" do
      get :index
      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to be_present
    end
  end

  describe "when user is admin" do
    before { sign_in create(:user, role: "admin") }

    describe "GET #index" do
      it "renders the dashboard" do
        create(:asset_sync_run, :completed)
        get :index
        expect(response).to have_http_status(:ok)
        expect(assigns(:runs)).to be_present
        expect(assigns(:page)).to be_a(Admin::SyncRuns::IndexPage)
      end

      it "counts as stale only the assets that are tracked", :aggregate_failures do
        create(:stock, symbol: "AAPL", last_synced_at: 3.days.ago)
        create(:stock, symbol: "MSFT", last_synced_at: nil)
        create(:stock, symbol: "KO", last_synced_at: 1.hour.ago)
        create(:stock, symbol: "RETIRED", last_synced_at: 3.months.ago)

        get :index

        expect(assigns(:page)).to have_attributes(stale_asset_count: 2, stale_assets: [have_attributes(symbol: "MSFT"), have_attributes(symbol: "AAPL")])
      end
    end

    describe "GET #show" do
      it "renders a run with its attempts" do
        run = create(:asset_sync_run)
        create(:asset_sync_attempt, run: run, symbol: "AAPL")
        get :show, params: { id: run.id }
        expect(response).to have_http_status(:ok)
        expect(assigns(:attempts).map(&:symbol)).to include("AAPL")
      end

      it "counts each price source's assets and failures" do
        run = create(:asset_sync_run)
        create(:asset_sync_attempt, run: run, price_source: "yahoo")
        create(:asset_sync_attempt, :failed, run: run, price_source: "yahoo")
        create(:asset_sync_attempt, run: run, price_source: "yfinance")

        get :show, params: { id: run.id }

        tallies = response.parsed_body.css("[id^=price_source_]").to_h { |node| [node["id"], node.text.squish] }
        expect(tallies).to eq("price_source_yahoo" => "From yahoo 2, 1 failed", "price_source_yfinance" => "From yfinance 1, 0 failed")
      end
    end
  end
end
