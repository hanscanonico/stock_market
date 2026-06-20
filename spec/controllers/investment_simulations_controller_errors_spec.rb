# frozen_string_literal: true

require "rails_helper"

RSpec.describe InvestmentSimulationsController, type: :controller do
  describe "GET #index" do
    context "simulation error handling" do
      let(:stock) { create(:stock) }

      context "when asset is selected but amount is missing" do
        it "assigns simulation_error :no_amount" do
          get :index, params: { asset_symbol: stock.symbol, start_date: 1.month.ago.to_date.to_s }
          expect(assigns(:sim).simulation_error).to eq(:no_amount)
        end
      end

      context "when asset is selected but custom amount is blank (zero)" do
        it "assigns simulation_error :no_amount" do
          get :index, params: { asset_symbol: stock.symbol, amount: "custom", custom_amount: "", start_date: 1.month.ago.to_date.to_s }
          expect(assigns(:sim).simulation_error).to eq(:no_amount)
        end
      end

      context "when asset and amount are present but start_date is missing" do
        it "assigns simulation_error :no_start_date" do
          get :index, params: { asset_symbol: stock.symbol, amount: 100 }
          expect(assigns(:sim).simulation_error).to eq(:no_start_date)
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
          expect(assigns(:sim).simulation_error).to eq(:start_after_end)
        end
      end

      context "when asset has no price data for the selected period" do
        it "assigns simulation_error :no_data" do
          get :index, params: {
            asset_symbol: stock.symbol,
            amount: 100,
            start_date: 1.month.ago.to_date.to_s
          }
          expect(assigns(:sim).simulation_error).to eq(:no_data)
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
          expect(assigns(:sim).simulation_error).to be_nil
        end
      end

      context "on fresh page load without any params" do
        it "does not assign simulation_error" do
          get :index
          expect(assigns(:sim).simulation_error).to be_nil
        end
      end
    end
  end
end
