# frozen_string_literal: true

require "rails_helper"

RSpec.describe InvestmentSimulationsController, type: :controller do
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
      end

      context "when just viewing without simulation" do
        it "does not increment count" do
          get :index

          expect(cookies[:investment_simulation_count]).to be_nil
        end
      end

      context "when under limit" do
        it "assigns simulation_limit_reached as false" do
          cookies[:investment_simulation_count] = {
            count: 3,
            date: Date.current.to_s
          }.to_json

          get :index

          expect(assigns(:simulation_limit_reached)).to eq(false)
        end
      end

      context "when at limit" do
        it "assigns simulation_limit_reached as true" do
          cookies[:investment_simulation_count] = {
            count: 5,
            date: Date.current.to_s
          }.to_json

          get :index

          expect(assigns(:simulation_limit_reached)).to eq(true)
        end
      end

      it "assigns remaining_simulations count" do
        cookies[:investment_simulation_count] = {
          count: 3,
          date: Date.current.to_s
        }.to_json

        get :index

        expect(assigns(:remaining_simulations)).to eq(2)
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

      it "assigns simulation_limit_reached as false" do
        get :index

        expect(assigns(:simulation_limit_reached)).to eq(false)
      end
    end
  end
end
