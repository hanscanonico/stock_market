# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::SyncRunsController, type: :controller do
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
    end

    describe "GET #show" do
      it "renders a run with its attempts" do
        run = create(:asset_sync_run)
        create(:asset_sync_attempt, run: run, symbol: "AAPL")
        get :show, params: { id: run.id }
        expect(response).to have_http_status(:ok)
        expect(assigns(:attempts).map(&:symbol)).to include("AAPL")
      end
    end
  end
end
