# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetsController, type: :controller do
  describe "GET #indicator" do
    render_views

    def datasets
      node = Nokogiri::HTML(response.body).at_css("[data-indicator-datasets-value]")
      JSON.parse(node["data-indicator-datasets-value"], symbolize_names: true)
    end

    let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
    let(:free_user) { create(:user) }
    let(:pro_user) { create(:user, :pro) }
    let!(:stock_values) do
      seed_asset_values(stock, (1..200).map { |i| i.days.ago.to_date }) do |_date, index|
        i = index + 1
        { open: 100.0, close: 100.0 + i, low: 95.0, high: 105.0 + i }
      end
    end

    it "returns http success" do
      get :indicator, params: { symbol: stock.symbol, kind: "sma" }
      expect(response).to have_http_status(:success)
    end

    context "as an unauthenticated user" do
      it "assigns empty datasets" do
        get :indicator, params: { symbol: stock.symbol, kind: "sma" }
        expect(datasets).to be_empty
      end

      it "returns http success" do
        get :indicator, params: { symbol: stock.symbol, kind: "sma" }
        expect(response).to have_http_status(:success)
      end
    end

    context "as a free user" do
      before { sign_in free_user }

      context "with period 50 requested" do
        it "assigns a single SMA 50 dataset" do
          get :indicator, params: { symbol: stock.symbol, kind: "sma", sma_periods: [50] }
          expect(datasets.length).to eq(1)
          expect(datasets.first[:label]).to eq("SMA 50")
        end
      end

      context "with no periods requested" do
        it "assigns no datasets" do
          get :indicator, params: { symbol: stock.symbol, kind: "sma" }
          expect(datasets).to be_empty
        end
      end
    end

    context "as a pro user" do
      before { sign_in pro_user }

      it "assigns datasets only for the requested periods" do
        get :indicator, params: { symbol: stock.symbol, kind: "sma", sma_periods: [20, 50, 100, 200] }
        labels = datasets.pluck(:label)
        expect(labels).to contain_exactly("SMA 20", "SMA 50", "SMA 100", "SMA 200")
      end

      context "with no periods requested" do
        it "assigns no datasets" do
          get :indicator, params: { symbol: stock.symbol, kind: "sma" }
          expect(datasets).to be_empty
        end
      end

      it "assigns only requested subset of periods" do
        get :indicator, params: { symbol: stock.symbol, kind: "sma", sma_periods: [20] }
        expect(datasets.pluck(:label)).to contain_exactly("SMA 20")
      end

      it "handles ema kind independently" do
        get :indicator, params: { symbol: stock.symbol, kind: "ema", ema_periods: [20] }
        expect(datasets.pluck(:label)).to contain_exactly("EMA 20")
      end
    end

    context "when comparison stock is present" do
      let(:other_stock) { create(:stock, symbol: "MSFT") }

      before { sign_in pro_user }

      it "assigns empty datasets" do
        get :indicator, params: { symbol: stock.symbol, kind: "sma", compare_with: other_stock.symbol }
        expect(datasets).to be_empty
      end
    end

    context "with date filtering" do
      before { sign_in pro_user }

      it "uses only values within the date range" do
        get :indicator, params: {
          symbol: stock.symbol,
          kind: "sma",
          start_date: 10.days.ago.to_date.to_s,
          end_date: Date.current.to_s,
          sma_periods: [20]
        }
        expect(datasets.first[:data].size).to eq(10)
      end
    end

    context "with warmup data" do
      before { sign_in pro_user }

      it "produces a non-nil SMA value for the first visible data point given prior history" do
        get :indicator, params: {
          symbol: stock.symbol,
          kind: "sma",
          start_date: 20.days.ago.to_date.to_s,
          end_date: Date.current.to_s,
          sma_periods: [20]
        }
        sma20 = datasets.find { |d| d[:label] == "SMA 20" }
        expect(sma20[:data].first).not_to be_nil
      end

      it "does not include warmup dates in the visible series" do
        get :indicator, params: {
          symbol: stock.symbol,
          kind: "sma",
          start_date: 20.days.ago.to_date.to_s,
          end_date: Date.current.to_s,
          sma_periods: [20]
        }
        expect(datasets.first[:data].size).to eq(20)
      end
    end
  end
end
