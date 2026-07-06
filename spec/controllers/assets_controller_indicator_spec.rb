# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetsController, type: :controller do
  describe "GET #indicator" do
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
        expect(assigns(:indicator)[:datasets]).to be_empty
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
          expect(assigns(:indicator)[:datasets].length).to eq(1)
          expect(assigns(:indicator)[:datasets].first[:label]).to eq("SMA 50")
        end
      end

      context "with no periods requested" do
        it "assigns no datasets" do
          get :indicator, params: { symbol: stock.symbol, kind: "sma" }
          expect(assigns(:indicator)[:datasets]).to be_empty
        end
      end
    end

    context "as a pro user" do
      before { sign_in pro_user }

      it "assigns datasets only for the requested periods" do
        get :indicator, params: { symbol: stock.symbol, kind: "sma", sma_periods: [20, 50, 100, 200] }
        labels = assigns(:indicator)[:datasets].pluck(:label)
        expect(labels).to contain_exactly("SMA 20", "SMA 50", "SMA 100", "SMA 200")
      end

      context "with no periods requested" do
        it "assigns no datasets" do
          get :indicator, params: { symbol: stock.symbol, kind: "sma" }
          expect(assigns(:indicator)[:datasets]).to be_empty
        end
      end

      it "assigns only requested subset of periods" do
        get :indicator, params: { symbol: stock.symbol, kind: "sma", sma_periods: [20] }
        expect(assigns(:indicator)[:datasets].pluck(:label)).to contain_exactly("SMA 20")
      end

      it "handles ema kind independently" do
        get :indicator, params: { symbol: stock.symbol, kind: "ema", ema_periods: [20] }
        expect(assigns(:indicator)[:datasets].pluck(:label)).to contain_exactly("EMA 20")
      end
    end

    context "when comparison stock is present" do
      let(:other_stock) { create(:stock, symbol: "MSFT") }

      before { sign_in pro_user }

      it "assigns empty datasets" do
        get :indicator, params: { symbol: stock.symbol, kind: "sma", compare_with: other_stock.symbol }
        expect(assigns(:indicator)[:datasets]).to be_empty
      end
    end

    context "with date filtering" do
      before { sign_in pro_user }

      it "uses only values within the date range" do
        get :indicator, params: {
          symbol: stock.symbol,
          kind: "sma",
          start_date: 10.days.ago.to_date.to_s,
          end_date: Date.current.to_s
        }
        expect(assigns(:asset_values).count).to eq(10)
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
        sma20 = assigns(:indicator)[:datasets].find { |d| d[:label] == "SMA 20" }
        expect(sma20[:data].first).not_to be_nil
      end

      it "does not include warmup dates in the visible asset_values" do
        get :indicator, params: {
          symbol: stock.symbol,
          kind: "sma",
          start_date: 20.days.ago.to_date.to_s,
          end_date: Date.current.to_s
        }
        expect(assigns(:asset_values).count).to eq(20)
      end

      it "does not load warmup without a start_date" do
        get :indicator, params: { symbol: stock.symbol, kind: "sma" }
        expect(assigns(:indicator)[:warmup_values]).to be_empty
      end
    end

    context "when display_currency differs from the asset's native currency" do
      let(:fx_pair) do
        create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
      end

      before do
        sign_in pro_user
        seed_asset_values(fx_pair, (1..210).map { |i| i.days.ago.to_date }) do |_date, _index|
          { close: 2.0, open: 2.0, high: 2.0, low: 2.0 }
        end
      end

      it "converts the warmup values so the rolling window stays in target currency" do
        get :indicator, params: {
          symbol: stock.symbol,
          kind: "sma",
          start_date: 20.days.ago.to_date.to_s,
          end_date: Date.current.to_s,
          display_currency: "EUR",
          sma_periods: [20]
        }
        warmup = assigns(:indicator)[:warmup_values]
        expect(warmup).not_to be_empty
        warmup.each do |v|
          original = stock_values.find { |sv| sv.date == v.date }
          expect(v.close).to be_within(0.01).of(original.close / 2.0)
        end
      end
    end
  end
end
