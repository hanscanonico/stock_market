# frozen_string_literal: true

require "rails_helper"

RSpec.describe InvestmentSimulationsController do
  describe "GET #index" do
    context "rate limiting for anonymous users" do
      let(:stock) { create(:stock) }

      before do
        create(:stock_value, asset: stock, date: 2.months.ago, close: 100.0)
        create(:stock_value, asset: stock, date: 1.month.ago, close: 110.0)
      end

      it "increments simulation count cookie on simulation" do
        get :index, params: {
          asset_symbol: stock.symbol,
          amount: 100,
          start_date: 2.months.ago.to_date.to_s
        }

        cookie_data = JSON.parse(cookies[:investment_simulation_count])
        expect(cookie_data["count"]).to eq(1)
        expect(cookie_data["date"]).to eq(Date.current.to_s)
      end

      it "increments count on subsequent simulations" do
        cookies[:investment_simulation_count] = {
          count: 2,
          date: Date.current.to_s
        }.to_json

        get :index, params: {
          asset_symbol: stock.symbol,
          amount: 100,
          start_date: 2.months.ago.to_date.to_s
        }

        cookie_data = JSON.parse(cookies[:investment_simulation_count])
        expect(cookie_data["count"]).to eq(3)
      end

      context "when date changes" do
        it "resets count" do
          cookies[:investment_simulation_count] = {
            count: 5,
            date: Date.yesterday.to_s
          }.to_json

          get :index, params: {
            asset_symbol: stock.symbol,
            amount: 100,
            start_date: 2.months.ago.to_date.to_s
          }

          cookie_data = JSON.parse(cookies[:investment_simulation_count])
          expect(cookie_data["count"]).to eq(1)
          expect(cookie_data["date"]).to eq(Date.current.to_s)
        end
      end

      context "when limit is reached" do
        it "denies access" do
          cookies[:investment_simulation_count] = {
            count: 5,
            date: Date.current.to_s
          }.to_json

          get :index, params: {
            asset_symbol: stock.symbol,
            amount: 100,
            start_date: 2.months.ago.to_date.to_s
          }

          expect(response).to redirect_to(new_user_session_path)
          expect(flash[:alert]).to include("daily limit")
        end

        it "keeps the simulation for after sign-in up to an address of 1,500 characters", :aggregate_failures do
          cookies[:investment_simulation_count] = { count: 5, date: Date.current.to_s }.to_json
          asked_for = { asset_symbol: stock.symbol, amount: "100", start_date: 2.months.ago.to_date.to_s }
          room = 1500 - investment_simulations_path(asked_for).size
          longest = asked_for.merge(amount: "100#{' ' * room}")

          get :index, params: longest
          expect(session["user_return_to"].size).to eq(1500)
          expect(Rack::Utils.parse_query(URI(session["user_return_to"]).query)).to eq(longest.stringify_keys)

          get :index, params: longest.merge(amount: "100#{' ' * (room + 1)}")
          expect(session["user_return_to"]).to eq(investment_simulations_path)
        end

        it "keeps only the simulator's own parameters" do
          cookies[:investment_simulation_count] = { count: 5, date: Date.current.to_s }.to_json
          asked_for = { asset_symbol: stock.symbol, amount: "100", start_date: 2.months.ago.to_date.to_s }

          get :index, params: asked_for.merge(utm_source: "news", frequency: { a: "b" })

          expect(session["user_return_to"]).to eq(investment_simulations_path(asked_for))
        end
      end

      it "counts neither the example that the page opens on nor what can't be simulated", :aggregate_failures do
        stock.update!(symbol: "SPY")
        [{}, { asset_symbol: "SPY", amount: "0" }].each do |params|
          get :index, params: params
          expect(cookies[:investment_simulation_count]).to be_nil
        end
      end
    end

    context "rate limiting for logged-in users" do
      let(:user) { create(:user) }
      let(:stock) { create(:stock) }

      before do
        sign_in user
        create(:stock_value, asset: stock, date: 2.months.ago, close: 100.0)
        create(:stock_value, asset: stock, date: 1.month.ago, close: 110.0)
      end

      it "allows access regardless of cookie count" do
        cookies[:investment_simulation_count] = {
          count: 100,
          date: Date.current.to_s
        }.to_json

        get :index, params: {
          asset_symbol: stock.symbol,
          amount: 100,
          start_date: 2.months.ago.to_date.to_s
        }

        expect(response).to have_http_status(:success)
      end

      it "does not increment simulation count" do
        get :index, params: {
          asset_symbol: stock.symbol,
          amount: 100,
          start_date: 2.months.ago.to_date.to_s
        }

        expect(cookies[:investment_simulation_count]).to be_nil
      end
    end
  end
end
