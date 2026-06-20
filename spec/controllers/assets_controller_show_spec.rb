# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetsController, type: :controller do
  describe "GET #show" do
    let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
    let!(:stock_value1) { create(:stock_value, asset: stock, date: 3.days.ago, close: 150.0) }
    let!(:stock_value2) { create(:stock_value, asset: stock, date: 2.days.ago, close: 151.0) }
    let!(:stock_value3) { create(:stock_value, asset: stock, date: 1.day.ago, close: 152.0) }
    let(:free_user) { create(:user) }
    let(:pro_user) { create(:user, :pro) }

    it "returns http success" do
      get :show, params: { symbol: stock.symbol }
      expect(response).to have_http_status(:success)
    end

    it "assigns the requested stock via @show" do
      get :show, params: { symbol: stock.symbol }
      expect(assigns(:show).asset).to eq(stock)
    end

    it "assigns stock values without date filter" do
      get :show, params: { symbol: stock.symbol }
      expect(assigns(:show).asset_values).to contain_exactly(stock_value1, stock_value2, stock_value3)
    end

    it "filters stock values by date range" do
      get :show, params: {
        symbol: stock.symbol,
        start_date: 2.days.ago.to_date.to_s,
        end_date: Date.current.to_s
      }

      expect(assigns(:show).asset_values).to contain_exactly(stock_value2, stock_value3)
    end

    it "assigns stocks for comparison dropdown excluding current stock" do
      create(:stock, symbol: "MSFT", name: "Microsoft")
      create(:stock, symbol: "GOOGL", name: "Google")

      get :show, params: { symbol: stock.symbol }

      expect(assigns(:show).assets.map(&:symbol)).to contain_exactly("MSFT", "GOOGL")
      expect(assigns(:show).assets.map(&:symbol)).not_to include(stock.symbol)
    end

    it "orders comparison stocks by name" do
      create(:stock, symbol: "ZZZ", name: "Z Company")
      create(:stock, symbol: "AAA", name: "A Company")

      get :show, params: { symbol: stock.symbol }

      expect(assigns(:show).assets.pluck(:name)).to eq(["A Company", "Z Company"])
    end

    context "without comparison stock" do
      it "does not assign comparison stock" do
        get :show, params: { symbol: stock.symbol }
        expect(assigns(:show).comparison_asset).to be_nil
        expect(assigns(:show).comparison_asset_values).to be_nil
      end

      it "generates chart data with single dataset" do
        get :show, params: { symbol: stock.symbol }

        chart_data = assigns(:show).chart_data
        expect(chart_data[:datasets].length).to eq(1)
        expect(chart_data[:datasets].first[:label]).to eq("Apple Inc.")
        expect(chart_data[:datasets].first[:data]).to eq([150.0, 151.0, 152.0])
      end

      it "sets chart title without comparison" do
        get :show, params: { symbol: stock.symbol }

        title = assigns(:show).chart_options[:plugins][:title][:text]
        expect(title).to eq("AAPL Price Chart")
      end

      it "assigns the returns strip" do
        get :show, params: { symbol: stock.symbol }

        returns = assigns(:show).returns_strip
        expect(returns).to be_an(Array)
        expect(returns.first).to include(:label, :value, :available)
      end
    end

    context "with comparison stock" do
      let(:comparison_asset) { create(:stock, symbol: "MSFT", name: "Microsoft Corporation") }

      before do
        sign_in free_user
        create(:stock_value, asset: comparison_asset, date: 3.days.ago, close: 300.0)
        create(:stock_value, asset: comparison_asset, date: 2.days.ago, close: 301.0)
        create(:stock_value, asset: comparison_asset, date: 1.day.ago, close: 302.0)
      end

      it "assigns comparison stock and values" do
        get :show, params: { symbol: stock.symbol, compare_with: comparison_asset.symbol }

        expect(assigns(:show).comparison_asset).to eq(comparison_asset)
        expect(assigns(:show).comparison_asset_values.count).to eq(3)
        expect(assigns(:show).comparison_asset_values.pluck(:close)).to contain_exactly(300.0, 301.0, 302.0)
      end

      it "generates chart data with two datasets" do
        get :show, params: { symbol: stock.symbol, compare_with: comparison_asset.symbol }

        chart_data = assigns(:show).chart_data
        expect(chart_data[:datasets].length).to eq(2)

        main_dataset = chart_data[:datasets].first
        expect(main_dataset[:label]).to eq(stock.name)
        expect(main_dataset[:borderColor]).to eq("rgb(14, 92, 58)")
        expect(main_dataset[:data].first).to be_within(0.001).of(0.0)

        comparison_dataset = chart_data[:datasets].second
        expect(comparison_dataset[:label]).to eq(comparison_asset.name)
        expect(comparison_dataset[:borderColor]).to eq("rgb(44, 82, 130)")
        expect(comparison_dataset[:data].first).to be_within(0.001).of(0.0)
      end

      it "defaults display_currency to nil" do
        get :show, params: { symbol: stock.symbol, compare_with: comparison_asset.symbol }
        expect(assigns(:show).display_currency).to be_nil
      end

      it "sets chart title with comparison" do
        get :show, params: { symbol: stock.symbol, compare_with: comparison_asset.symbol }
        title = assigns(:show).chart_options[:plugins][:title][:text]
        expect(title).to eq("AAPL Price Chart vs MSFT")
      end

      it "handles missing comparison data gracefully" do
        comparison_asset_no_data = create(:stock, symbol: "EMPTY")
        get :show, params: { symbol: stock.symbol, compare_with: comparison_asset_no_data.symbol }
        expect(assigns(:show).chart_data[:datasets].length).to eq(1)
      end

      it "filters comparison stock values by date range" do
        comparison_asset.asset_values.destroy_all
        comparison_value_old = create(:stock_value, asset: comparison_asset, date: 5.days.ago, close: 298.0)
        comparison_value_recent = create(:stock_value, asset: comparison_asset, date: 1.day.ago, close: 302.0)

        get :show, params: {
          symbol: stock.symbol,
          compare_with: comparison_asset.symbol,
          start_date: 2.days.ago.to_date.to_s,
          end_date: Date.current.to_s
        }

        expect(assigns(:show).comparison_asset_values).to contain_exactly(comparison_value_recent)
        expect(assigns(:show).comparison_asset_values).not_to include(comparison_value_old)
      end

      context "when comparison stock ID is invalid" do
        it "handles gracefully" do
          get :show, params: { symbol: stock.symbol, compare_with: "INVALID" }
          expect(assigns(:show).comparison_asset).to be_nil
          expect(assigns(:show).comparison_asset_values).to be_nil
        end
      end
    end

    context "date parsing" do
      before { sign_in free_user }

      it "parses valid start_date" do
        get :show, params: { symbol: stock.symbol, start_date: "2025-01-01" }
        expect(assigns(:show).start_date).to eq(Date.parse("2025-01-01"))
      end

      it "parses valid end_date" do
        get :show, params: { symbol: stock.symbol, end_date: "2025-12-31" }
        expect(assigns(:show).end_date).to eq(Date.parse("2025-12-31"))
      end

      it "handles invalid date gracefully" do
        get :show, params: { symbol: stock.symbol, start_date: "invalid-date" }
        expect(assigns(:show).start_date).to be_nil
      end

      it "handles blank date" do
        get :show, params: { symbol: stock.symbol, start_date: "" }
        expect(assigns(:show).start_date).to be_nil
      end
    end

    context "with display_currency param" do
      let(:fx_pair) do
        create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
      end

      before do
        sign_in pro_user
        create(:stock_value, asset: fx_pair, date: 3.days.ago.to_date, close: 1.1, open: 1.09, high: 1.11, low: 1.08)
        create(:stock_value, asset: fx_pair, date: 2.days.ago.to_date, close: 1.2, open: 1.19, high: 1.21, low: 1.18)
        create(:stock_value, asset: fx_pair, date: 1.day.ago.to_date,  close: 1.0, open: 0.99, high: 1.01, low: 0.98)
      end

      it "defaults display_currency to the asset's native currency" do
        get :show, params: { symbol: stock.symbol }
        expect(assigns(:show).display_currency).to eq(stock.currency)
      end

      context "when a valid FX pair exists" do
        it "sets display_currency from params" do
          get :show, params: { symbol: stock.symbol, display_currency: "EUR" }
          expect(assigns(:show).display_currency).to eq("EUR")
        end
      end

      it "falls back to native currency for an unknown display_currency" do
        get :show, params: { symbol: stock.symbol, display_currency: "ZZZ" }
        expect(assigns(:show).display_currency).to eq(stock.currency)
      end

      it "assigns available_currencies including native and reachable currencies" do
        get :show, params: { symbol: stock.symbol }
        expect(assigns(:show).available_currencies).to include(stock.currency, "EUR")
      end

      it "converts chart data prices to the selected currency" do
        get :show, params: { symbol: stock.symbol, display_currency: "EUR" }
        first_converted = assigns(:show).chart_data[:datasets].first[:data].first
        expect(first_converted).to be_within(0.01).of(150.0 / 1.1)
      end

      it "converts price_stats to the selected currency" do
        get :show, params: { symbol: stock.symbol, display_currency: "EUR" }
        price_stats = assigns(:show).price_stats
        expect(price_stats[:first_price]).to be_within(0.01).of(150.0 / 1.1)
        expect(price_stats[:last_price]).to  be_within(0.01).of(152.0 / 1.0)
      end

      context "when display_currency equals native currency" do
        it "does not convert" do
          get :show, params: { symbol: stock.symbol, display_currency: stock.currency }
          expect(assigns(:show).chart_data[:datasets].first[:data]).to eq([150.0, 151.0, 152.0])
        end
      end
    end

    context "price statistics" do
      context "when stock has multiple values" do
        it "assigns price_stats" do
          get :show, params: { symbol: stock.symbol }

          price_stats = assigns(:show).price_stats
          expect(price_stats).to be_present
          expect(price_stats[:first_price]).to eq(150.0)
          expect(price_stats[:last_price]).to eq(152.0)
          expect(price_stats[:price_change]).to eq(2.0)
          expect(price_stats[:percent_change]).to be_within(0.01).of(1.33)
        end
      end

      context "when stock has only one value" do
        it "does not assign price_stats" do
          single_value_stock = create(:stock)
          create(:stock_value, asset: single_value_stock, date: Date.current, close: 100.0)
          get :show, params: { symbol: single_value_stock.symbol }
          expect(assigns(:show).price_stats).to be_nil
        end
      end

      context "when stock has no values" do
        it "does not assign price_stats" do
          empty_stock = create(:stock)
          get :show, params: { symbol: empty_stock.symbol }
          expect(assigns(:show).price_stats).to be_nil
        end
      end

      it "handles zero first price gracefully" do
        zero_price_stock = create(:stock)
        create(:stock_value, asset: zero_price_stock, date: 2.days.ago, open: 0.0, high: 5.0, low: 0.0, close: 0.0)
        create(:stock_value, asset: zero_price_stock, date: 1.day.ago, close: 100.0)
        get :show, params: { symbol: zero_price_stock.symbol }
        expect(assigns(:show).price_stats[:percent_change]).to eq(0)
      end
    end
  end
end
