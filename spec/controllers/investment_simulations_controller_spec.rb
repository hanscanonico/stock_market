# frozen_string_literal: true

require "rails_helper"

RSpec.describe InvestmentSimulationsController, type: :controller do
  describe "GET #index" do
    it "returns http success" do
      get :index
      expect(response).to have_http_status(:success)
    end

    it "assigns all stocks" do
      stock1 = create(:stock)
      stock2 = create(:stock)

      get :index

      expect(assigns(:assets).map(&:symbol)).to contain_exactly(stock1.symbol, stock2.symbol)
    end

    it "sets default frequency to monthly" do
      get :index

      expect(assigns(:frequency)).to eq("monthly")
    end

    it "sets quick_select_base_params" do
      get :index

      expect(assigns(:quick_select_base_params)).to be_a(Hash)
    end

    context "without stock_id" do
      it "does not assign stock or result" do
        get :index

        expect(assigns(:asset)).to be_nil
        expect(assigns(:result)).to be_nil
      end
    end

    context "with valid parameters" do
      let(:stock) { create(:stock) }

      before do
        create(:stock_value, asset: stock, date: 3.months.ago, close: 100.0)
        create(:stock_value, asset: stock, date: 2.months.ago, close: 110.0)
        create(:stock_value, asset: stock, date: 1.month.ago, close: 120.0)
      end

      it "assigns the requested stock" do
        get :index, params: {
          asset_symbol: stock.symbol,
          amount: 100,
          start_date: 3.months.ago.to_date.to_s
        }

        expect(assigns(:asset)).to eq(stock)
      end

      it "calculates simulation result" do
        get :index, params: {
          asset_symbol: stock.symbol,
          amount: 100,
          start_date: 3.months.ago.to_date.to_s
        }

        result = assigns(:result)
        expect(result).to be_present
        expect(result[:total_invested]).to be_positive
        expect(result[:final_value]).to be_positive
      end

      it "assigns chart_data" do
        get :index, params: {
          asset_symbol: stock.symbol,
          amount: 100,
          start_date: 3.months.ago.to_date.to_s
        }

        expect(assigns(:chart_data)).to be_present
        expect(assigns(:chart_data)[:labels]).to be_an(Array)
        expect(assigns(:chart_data)[:datasets]).to be_an(Array)
      end

      it "assigns chart_options" do
        get :index, params: {
          asset_symbol: stock.symbol,
          amount: 100,
          start_date: 3.months.ago.to_date.to_s
        }

        expect(assigns(:chart_options)).to be_present
        expect(assigns(:chart_options)[:plugins][:title][:text]).to include("Investment Growth")
      end
    end

    context "with comparison stock" do
      let(:pro_user) { create(:user, :pro) }
      let(:main_stock) { create(:stock, name: "Main Stock") }
      let(:comparison_stock) { create(:stock, name: "Comparison Stock") }

      before do
        sign_in pro_user
        create(:stock_value, asset: main_stock, date: 2.months.ago, close: 100.0)
        create(:stock_value, asset: main_stock, date: 1.month.ago, close: 110.0)
        create(:stock_value, asset: comparison_stock, date: 2.months.ago, close: 200.0)
        create(:stock_value, asset: comparison_stock, date: 1.month.ago, close: 220.0)
      end

      it "assigns comparison stock" do
        get :index, params: {
          asset_symbol: main_stock.symbol,
          comparison_asset_symbol: comparison_stock.symbol,
          amount: 100,
          start_date: 2.months.ago.to_date.to_s
        }

        expect(assigns(:comparison_asset)).to eq(comparison_stock)
      end

      it "includes comparison data in result" do
        get :index, params: {
          asset_symbol: main_stock.symbol,
          comparison_asset_symbol: comparison_stock.symbol,
          amount: 100,
          start_date: 2.months.ago.to_date.to_s
        }

        result = assigns(:result)
        expect(result[:comparison]).to be_present
        expect(result[:comparison][:total_invested]).to be_positive
      end

      it "includes comparison in chart title" do
        get :index, params: {
          asset_symbol: main_stock.symbol,
          comparison_asset_symbol: comparison_stock.symbol,
          amount: 100,
          start_date: 2.months.ago.to_date.to_s
        }

        chart_options = assigns(:chart_options)
        title = chart_options[:plugins][:title][:text]
        expect(title).to include("Main Stock")
        expect(title).to include("Comparison Stock")
      end
    end

    context "with frequency parameter" do
      it "accepts monthly frequency" do
        get :index, params: { frequency: "monthly" }

        expect(assigns(:frequency)).to eq("monthly")
      end

      it "accepts yearly frequency" do
        get :index, params: { frequency: "yearly" }

        expect(assigns(:frequency)).to eq("yearly")
      end
    end

    context "date parsing" do
      it "parses valid start_date" do
        get :index, params: { start_date: "2025-01-01" }

        expect(assigns(:start_date)).to eq(Date.parse("2025-01-01"))
      end

      it "parses valid end_date" do
        get :index, params: { end_date: "2025-12-31" }

        expect(assigns(:end_date)).to eq(Date.parse("2025-12-31"))
      end

      it "handles invalid date gracefully" do
        get :index, params: { start_date: "invalid-date" }

        expect(assigns(:start_date)).to be_nil
      end

      it "handles blank date" do
        get :index, params: { start_date: "" }

        expect(assigns(:start_date)).to be_nil
      end
    end

    context "with invalid stock_id" do
      it "does not calculate result for non-existent stock" do
        get :index, params: {
          asset_symbol: "INVALID",
          amount: 100,
          start_date: 1.month.ago.to_date.to_s
        }

        expect(assigns(:asset)).to be_nil
        expect(assigns(:result)).to be_nil
      end
    end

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

    context "simulation error handling" do
      let(:stock) { create(:stock) }

      context "when asset is selected but amount is missing" do
        it "assigns simulation_error :no_amount" do
          get :index, params: { asset_symbol: stock.symbol, start_date: 1.month.ago.to_date.to_s }
          expect(assigns(:simulation_error)).to eq(:no_amount)
        end
      end

      context "when asset is selected but custom amount is blank (zero)" do
        it "assigns simulation_error :no_amount" do
          get :index, params: { asset_symbol: stock.symbol, amount: "custom", custom_amount: "", start_date: 1.month.ago.to_date.to_s }
          expect(assigns(:simulation_error)).to eq(:no_amount)
        end
      end

      context "when asset and amount are present but start_date is missing" do
        it "assigns simulation_error :no_start_date" do
          get :index, params: { asset_symbol: stock.symbol, amount: 100 }
          expect(assigns(:simulation_error)).to eq(:no_start_date)
        end
      end

      context "when start_date is after end_date" do
        it "assigns simulation_error :start_after_end" do
          get :index, params: {
            asset_symbol: stock.symbol,
            amount: 100,
            start_date: 1.month.from_now.to_date.to_s,
            end_date: 1.month.ago.to_date.to_s
          }
          expect(assigns(:simulation_error)).to eq(:start_after_end)
        end
      end

      context "when asset has no price data for the selected period" do
        it "assigns simulation_error :no_data" do
          get :index, params: {
            asset_symbol: stock.symbol,
            amount: 100,
            start_date: 1.month.ago.to_date.to_s
          }
          expect(assigns(:simulation_error)).to eq(:no_data)
        end
      end

      context "when simulation succeeds" do
        before do
          create(:stock_value, asset: stock, date: 2.months.ago, close: 100.0)
          create(:stock_value, asset: stock, date: 1.month.ago, close: 110.0)
        end

        it "does not assign simulation_error" do
          get :index, params: {
            asset_symbol: stock.symbol,
            amount: 100,
            start_date: 2.months.ago.to_date.to_s
          }
          expect(assigns(:simulation_error)).to be_nil
        end
      end

      context "on fresh page load without any params" do
        it "does not assign simulation_error" do
          get :index
          expect(assigns(:simulation_error)).to be_nil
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

      it "assigns simulation_limit_reached as false" do
        get :index

        expect(assigns(:simulation_limit_reached)).to eq(false)
      end
    end
  end
end
