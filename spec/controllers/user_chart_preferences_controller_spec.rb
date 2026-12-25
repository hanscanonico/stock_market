# frozen_string_literal: true

require "rails_helper"

RSpec.describe UserChartPreferencesController do
  let(:user) { create(:user) }
  let(:stock) { create(:stock, symbol: "AAPL") }

  describe "POST #add_indicator" do
    context "when anonymous" do
      it "returns the turbo_stream that adds the indicator" do
        post :add_indicator, params: { symbol: stock.symbol, kind: "rsi" }, format: :turbo_stream
        expect(response).to have_http_status(:ok)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      end

      it "persists nothing" do
        post :add_indicator, params: { symbol: stock.symbol, kind: "rsi" }, format: :turbo_stream
        expect(UserChartPreference.count).to eq(0)
      end
    end

    context "when signed in" do
      before { sign_in user }

      it "appends a new entry to enabled_indicators" do
        post :add_indicator, params: { symbol: stock.symbol, kind: "rsi" }, format: :turbo_stream
        pref = user.chart_preferences.find_by(asset_id: stock.id)
        expect(pref).not_to be_nil
        expect(pref.enabled_indicators.pluck("kind")).to include("rsi")
      end

      it "is idempotent — adding the same indicator twice keeps only one entry" do
        post :add_indicator, params: { symbol: stock.symbol, kind: "rsi" }, format: :turbo_stream
        post :add_indicator, params: { symbol: stock.symbol, kind: "rsi" }, format: :turbo_stream
        pref = user.chart_preferences.find_by(asset_id: stock.id)
        expect(pref.enabled_indicators.count { |e| e["kind"] == "rsi" }).to eq(1)
      end

      context "with the indicator already saved, from another tab" do
        render_views

        let(:sma) { { "kind" => "sma", "position" => 0, "params" => { "periods" => [50] } } }
        let(:rsi) { { "kind" => "rsi", "position" => 1, "params" => { "periods" => [7] } } }
        let!(:pref) { user.chart_preferences.create!(asset_id: stock.id, enabled_indicators: [sma, rsi]) }

        it "draws it with its saved settings and saves nothing", :aggregate_failures do
          post :add_indicator, params: { symbol: stock.symbol, kind: "rsi" }, format: :turbo_stream

          expect(response.body).to include('target="indicator_panes"', 'id="indicator_rsi"')
          expect(assigns(:frame_src)).to include({ rsi_periods: [7] }.to_query)
          expect(pref.reload.enabled_indicators).to eq([sma, rsi])
        end

        it "draws an entry saved without settings at the default period" do
          pref.update!(enabled_indicators: [sma, rsi.except("params")])
          post :add_indicator, params: { symbol: stock.symbol, kind: "rsi" }, format: :turbo_stream

          expect(assigns(:frame_src)).to include({ rsi_periods: [14] }.to_query)
        end
      end

      it "rejects an unknown indicator kind" do
        post :add_indicator, params: { symbol: stock.symbol, kind: "fake_indicator" }, format: :turbo_stream
        expect(response).to have_http_status(:unprocessable_content)
      end

      it "returns turbo_stream format" do
        post :add_indicator, params: { symbol: stock.symbol, kind: "sma" }, format: :turbo_stream
        expect(response).to have_http_status(:ok)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      end

      it "builds @frame_src with the forwarded chart context params" do
        post :add_indicator,
             params: { symbol: stock.symbol, kind: "sma",
                       display_currency: "EUR", start_date: "2024-01-01",
                       end_date: "2024-12-31" },
             format: :turbo_stream
        expect(assigns(:frame_src)).to include("display_currency=EUR")
        expect(assigns(:frame_src)).to include("start_date=2024-01-01")
        expect(assigns(:frame_src)).to include("end_date=2024-12-31")
      end
    end

    context "with a pro user" do
      let(:user) { create(:user, :pro) }

      before { sign_in user }

      %w[rsi stochastic_rsi].each do |kind|
        it "starts a new #{kind} pane at period 14" do
          post :add_indicator, params: { symbol: stock.symbol, kind: kind }, format: :turbo_stream
          entry = user.chart_preferences.find_by(asset_id: stock.id).enabled_indicators.find { |e| e["kind"] == kind }
          expect(entry["params"]).to eq("periods" => [14])
        end
      end
    end
  end

  describe "DELETE #remove_indicator" do
    context "when anonymous" do
      it "returns the turbo_stream that removes the indicator" do
        delete :remove_indicator, params: { symbol: stock.symbol, kind: "rsi" }, format: :turbo_stream
        expect(response).to have_http_status(:ok)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      end
    end

    context "when signed in" do
      let!(:pref) do
        user.chart_preferences.create!(asset_id: stock.id, enabled_indicators: [
          { "kind" => "rsi", "position" => 0, "params" => { "periods" => [14] } }
        ])
      end

      before { sign_in user }

      it "removes the entry from enabled_indicators" do
        delete :remove_indicator, params: { symbol: stock.symbol, kind: "rsi" }, format: :turbo_stream
        pref.reload
        expect(pref.enabled_indicators.pluck("kind")).not_to include("rsi")
      end

      it "returns turbo_stream" do
        delete :remove_indicator, params: { symbol: stock.symbol, kind: "rsi" }, format: :turbo_stream
        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe "PATCH #update_params" do
    context "when signed in as a free user" do
      before do
        sign_in user
        user.chart_preferences.create!(asset_id: stock.id, enabled_indicators: [
          { "kind" => "sma", "position" => 0, "params" => { "periods" => [50] } }
        ])
      end

      it "persists all authorized periods" do
        patch :update_params, params: { symbol: stock.symbol, kind: "sma", sma_periods: [20, 50] }
        sma_entry = user.chart_preferences.find_by(asset_id: stock.id)
                        .enabled_indicators.find { |e| e["kind"] == "sma" }
        expect(sma_entry["params"]["periods"]).to contain_exactly(20, 50)
      end

      it "leaves out a period we don't offer" do
        patch :update_params, params: { symbol: stock.symbol, kind: "sma", sma_periods: %w[7 50 all] }

        expect(user.chart_preferences.sole.enabled_indicators.sole["params"]).to eq("periods" => [50])
      end

      it "leads to the frame drawn with them, in the page's window" do
        patch :update_params, params: { symbol: stock.symbol, kind: "sma", sma_periods: [50], start_date: "2026-01-02" }

        expect(response).to redirect_to(
          indicator_instrument_path(stock.symbol, kind: "sma", start_date: "2026-01-02", sma_periods: [50])
        )
      end
    end

    context "with a token older than the session, once error reporting has read the member" do
      before { allow(Sentry).to receive_messages(initialized?: true, set_user: nil) }

      around do |example|
        ActionController::Base.allow_forgery_protection = true
        example.run
      ensure
        ActionController::Base.allow_forgery_protection = false
      end

      it "leaves the member remembered in every browser" do
        user.remember_me!
        sign_in user
        patch :update_params, params: { symbol: stock.symbol, kind: "sma", sma_periods: [20], authenticity_token: "old" }

        expect(user.reload.remember_created_at).to be_present
      end
    end

    context "when signed in as a pro user" do
      let(:pro_user) { create(:user, plan: :pro) }

      before do
        sign_in pro_user
        pro_user.chart_preferences.create!(asset_id: stock.id, enabled_indicators: [
          { "kind" => "sma", "position" => 0, "params" => { "periods" => [50] } }
        ])
      end

      it "persists all authorized periods" do
        patch :update_params, params: { symbol: stock.symbol, kind: "sma", sma_periods: [20, 50] }
        sma_entry = pro_user.chart_preferences.find_by(asset_id: stock.id)
                            .enabled_indicators.find { |e| e["kind"] == "sma" }
        expect(sma_entry["params"]["periods"]).to contain_exactly(20, 50)
      end
    end
  end

  describe "PATCH #reorder" do
    context "when anonymous" do
      it "returns unauthorized" do
        patch :reorder, params: { symbol: stock.symbol, positions: %w[rsi macd] }
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context "when signed in" do
      before do
        sign_in user
        user.chart_preferences.create!(asset_id: stock.id, enabled_indicators: [
          { "kind" => "rsi", "position" => 0, "params" => {} },
          { "kind" => "macd", "position" => 1, "params" => {} }
        ])
      end

      it "updates positions according to submitted order" do
        patch :reorder, params: { symbol: stock.symbol, positions: %w[macd rsi] }
        pref = user.chart_preferences.find_by(asset_id: stock.id)
        macd = pref.enabled_indicators.find { |e| e["kind"] == "macd" }
        rsi  = pref.enabled_indicators.find { |e| e["kind"] == "rsi" }
        expect(macd["position"]).to eq(0)
        expect(rsi["position"]).to eq(1)
      end

      it "returns ok" do
        patch :reorder, params: { symbol: stock.symbol, positions: %w[rsi macd] }
        expect(response).to have_http_status(:ok)
      end

      context "with an indicator saved twice" do
        before do
          rsi = { "kind" => "rsi", "position" => 0, "params" => {} }
          user.chart_preferences.sole.update!(enabled_indicators: [rsi, rsi, rsi.merge("kind" => "macd")])
        end

        it "saves each indicator once, in the submitted order" do
          patch :reorder, params: { symbol: stock.symbol, positions: %w[macd rsi] }
          expect(user.chart_preferences.sole.enabled_indicators).to eq([
            { "kind" => "macd", "position" => 0, "params" => {} }, { "kind" => "rsi", "position" => 1, "params" => {} }
          ])
        end
      end
    end
  end
end
