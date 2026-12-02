# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena::Backtests", type: :request do
  let(:user) { create(:user) }

  describe "GET /alpha-arena/backtests/new" do
    it "redirects a guest to sign in" do
      get new_arena_backtest_path

      expect(response).to redirect_to(new_user_session_path)
    end

    context "with the feature off for the user" do
      it "sends them back to the Arena" do
        sign_in user
        get new_arena_backtest_path

        expect(response).to redirect_to(alpha_arena_path)
      end
    end

    context "with the feature on for the user" do
      it "renders the form, free plan included" do
        Flipper.enable_actor(:arena_backtests, user)
        sign_in user
        get new_arena_backtest_path

        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe "GET /alpha-arena/backtests/:token" do
    let(:user) { create(:user, :pro) }
    let(:backtest) { create(:arena_backtest, :succeeded, user: user) }

    it "shows the run to anyone holding the link, unindexed" do
      get arena_backtest_path(backtest)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('name="robots" content="noindex')
    end

    it "offers entering the Arena to its owner only" do
      get arena_backtest_path(backtest)
      expect(response.body).not_to include("Enter this in the Arena")

      sign_in user
      get arena_backtest_path(backtest)
      expect(response.body).to include("Enter this in the Arena")
    end

    it "answers 404 for an unknown token" do
      get arena_backtest_path("not-a-token")

      expect(response).to have_http_status(:not_found)
    end
  end
end
