# frozen_string_literal: true

require "rails_helper"

RSpec.describe StocksController, type: :controller do
  describe "GET #index" do
    it "returns http success" do
      get :index
      expect(response).to have_http_status(:success)
    end

    it "assigns all stocks ordered by symbol" do
      stock1 = create(:stock, symbol: "B")
      stock2 = create(:stock, symbol: "A")
      stock3 = create(:stock, symbol: "C")

      get :index

      expect(assigns(:stocks)).to eq([stock2, stock1, stock3])
    end

    it "assigns pagy object" do
      create_list(:stock, 3)

      get :index

      expect(assigns(:pagy)).to be_a(Pagy)
      expect(assigns(:pagy).count).to eq(3)
    end

    it "paginates results" do
      create_list(:stock, 30)

      get :index, params: { page: 1 }

      expect(assigns(:stocks).count).to eq(25)
      expect(assigns(:pagy).page).to eq(1)
      expect(assigns(:pagy).pages).to eq(2)
    end

    it "respects page parameter" do
      create_list(:stock, 30)

      get :index, params: { page: 2 }

      expect(assigns(:stocks).count).to eq(5)
      expect(assigns(:pagy).page).to eq(2)
    end

    it "respects items parameter for page size" do
      create_list(:stock, 60)

      get :index, params: { items: 50 }

      expect(assigns(:stocks).count).to eq(50)
      expect(assigns(:pagy).limit).to eq(50)
      expect(assigns(:pagy).pages).to eq(2)
    end

    it "limits items parameter to max_items" do
      create_list(:stock, 150)

      get :index, params: { items: 200 }

      expect(assigns(:stocks).count).to eq(100) # max_items is 100
      expect(assigns(:pagy).limit).to eq(100)
    end

    it "preserves search query in pagination" do
      create(:stock, symbol: "AAPL", name: "Apple")
      29.times { |i| create(:stock, symbol: "TEST#{i}", name: "Test Stock #{i}") }

      get :index, params: { search: "app", page: 1 }

      expect(assigns(:search_query)).to eq("app")
      expect(assigns(:stocks).count).to eq(1)
    end

    it "filters by search query with pagination" do
      create(:stock, symbol: "AAPL", name: "Apple")
      create(:stock, symbol: "MSFT", name: "Microsoft")
      create(:stock, symbol: "GOOGL", name: "Google")

      get :index, params: { search: "app" }

      expect(assigns(:stocks).count).to eq(1)
      expect(assigns(:stocks).first.symbol).to eq("AAPL")
    end

    it "assigns categories and selected_category" do
      get :index

      expect(assigns(:categories)).to be_an(Array)
      expect(assigns(:categories)).to include("stock", "crypto", "index")
      expect(assigns(:selected_category)).to eq("all")
    end

    it "filters by category" do
      create(:stock, symbol: "AAPL", category: :stock)
      stock2 = create(:stock, symbol: "BTC", category: :crypto)
      create(:stock, symbol: "SPY", category: :index)

      get :index, params: { category: "crypto" }

      expect(assigns(:stocks)).to eq([stock2])
      expect(assigns(:selected_category)).to eq("crypto")
    end

    it "returns all stocks when category is 'all'" do
      create(:stock, symbol: "AAPL", category: :stock)
      create(:stock, symbol: "BTC", category: :crypto)

      get :index, params: { category: "all" }

      expect(assigns(:stocks).count).to eq(2)
      expect(assigns(:selected_category)).to eq("all")
    end

    it "returns all stocks when category is not provided" do
      create(:stock, symbol: "AAPL", category: :stock)
      create(:stock, symbol: "BTC", category: :crypto)

      get :index

      expect(assigns(:stocks).count).to eq(2)
    end

    it "combines search and category filtering" do
      create(:stock, symbol: "AAPL", name: "Apple", category: :stock)
      create(:stock, symbol: "APPL.X", name: "Apple Crypto Token", category: :crypto)
      create(:stock, symbol: "MSFT", name: "Microsoft", category: :stock)

      get :index, params: { search: "apple", category: "stock" }

      expect(assigns(:stocks).count).to eq(1)
      expect(assigns(:stocks).first.symbol).to eq("AAPL")
    end

    it "eager loads latest_stock_value association" do
      stock = create(:stock)
      create(:stock_value, stock: stock, date: Date.current)

      get :index

      expect(assigns(:stocks).first.association(:latest_stock_value)).to be_loaded
    end
  end

  describe "GET #show" do
    let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
    let!(:stock_value1) { create(:stock_value, stock: stock, date: 3.days.ago, close: 150.0) }
    let!(:stock_value2) { create(:stock_value, stock: stock, date: 2.days.ago, close: 151.0) }
    let!(:stock_value3) { create(:stock_value, stock: stock, date: 1.day.ago, close: 152.0) }

    it "returns http success" do
      get :show, params: { id: stock.id }
      expect(response).to have_http_status(:success)
    end

    it "assigns the requested stock" do
      get :show, params: { id: stock.id }
      expect(assigns(:stock)).to eq(stock)
    end

    it "assigns stock values without date filter" do
      get :show, params: { id: stock.id }
      expect(assigns(:stock_values)).to contain_exactly(stock_value1, stock_value2, stock_value3)
    end

    it "filters stock values by date range" do
      get :show, params: {
        id: stock.id,
        start_date: 2.days.ago.to_date.to_s,
        end_date: Date.current.to_s
      }

      expect(assigns(:stock_values)).to contain_exactly(stock_value2, stock_value3)
    end

    it "assigns stocks for comparison dropdown excluding current stock" do
      other_stock1 = create(:stock, symbol: "MSFT", name: "Microsoft")
      other_stock2 = create(:stock, symbol: "GOOGL", name: "Google")

      get :show, params: { id: stock.id }

      expect(assigns(:stocks)).to contain_exactly(other_stock1, other_stock2)
      expect(assigns(:stocks)).not_to include(stock)
    end

    it "orders comparison stocks by name" do
      create(:stock, symbol: "ZZZ", name: "Z Company")
      create(:stock, symbol: "AAA", name: "A Company")

      get :show, params: { id: stock.id }

      expect(assigns(:stocks).pluck(:name)).to eq(["A Company", "Z Company"])
    end

    context "without comparison stock" do
      it "does not assign comparison stock" do
        get :show, params: { id: stock.id }
        expect(assigns(:comparison_stock)).to be_nil
        expect(assigns(:comparison_stock_values)).to be_nil
      end

      it "generates chart data with single dataset" do
        get :show, params: { id: stock.id }

        chart_data = assigns(:chart_data)
        expect(chart_data[:datasets].length).to eq(1)
        expect(chart_data[:datasets].first[:label]).to eq("Apple Inc.")
        expect(chart_data[:datasets].first[:data]).to eq([150.0, 151.0, 152.0])
      end

      it "sets chart title without comparison" do
        get :show, params: { id: stock.id }

        chart_options = assigns(:chart_options)
        title = chart_options[:plugins][:title][:text]
        expect(title).to eq("AAPL Stock Price Chart")
      end
    end

    context "with comparison stock" do
      let(:comparison_stock) { create(:stock, symbol: "MSFT", name: "Microsoft Corporation") }

      before do
        # Create comparison stock values
        create(:stock_value, stock: comparison_stock, date: 3.days.ago, close: 300.0)
        create(:stock_value, stock: comparison_stock, date: 2.days.ago, close: 301.0)
        create(:stock_value, stock: comparison_stock, date: 1.day.ago, close: 302.0)
      end

      it "assigns comparison stock and values" do
        get :show, params: { id: stock.id, compare_with: comparison_stock.id }

        expect(assigns(:comparison_stock)).to eq(comparison_stock)
        expect(assigns(:comparison_stock_values).count).to eq(3)
        expect(assigns(:comparison_stock_values).pluck(:close)).to contain_exactly(300.0, 301.0, 302.0)
      end

      it "generates chart data with two datasets" do
        get :show, params: { id: stock.id, compare_with: comparison_stock.id }

        chart_data = assigns(:chart_data)
        expect(chart_data[:datasets].length).to eq(2)

        # Main stock dataset
        main_dataset = chart_data[:datasets].first
        expect(main_dataset[:label]).to eq(stock.name)
        expect(main_dataset[:borderColor]).to eq("rgb(75, 192, 192)")
        expect(main_dataset[:data]).to eq([150.0, 151.0, 152.0])

        # Comparison stock dataset
        comparison_dataset = chart_data[:datasets].second
        expect(comparison_dataset[:label]).to eq(comparison_stock.name)
        expect(comparison_dataset[:borderColor]).to eq("rgb(255, 99, 132)")
        expect(comparison_dataset[:data]).to eq([300.0, 301.0, 302.0])
      end

      it "sets chart title with comparison" do
        get :show, params: { id: stock.id, compare_with: comparison_stock.id }

        chart_options = assigns(:chart_options)
        title = chart_options[:plugins][:title][:text]
        expect(title).to eq("AAPL Stock Price Chart vs MSFT")
      end

      it "handles missing comparison data gracefully" do
        # Comparison stock has no data
        comparison_stock_no_data = create(:stock, symbol: "EMPTY")

        get :show, params: { id: stock.id, compare_with: comparison_stock_no_data.id }

        chart_data = assigns(:chart_data)
        expect(chart_data[:datasets].length).to eq(1) # Only main stock dataset
      end

      it "filters comparison stock values by date range" do
        # Clear existing values to avoid conflicts
        comparison_stock.stock_values.destroy_all

        comparison_value_old = create(:stock_value, stock: comparison_stock, date: 5.days.ago, close: 298.0)
        comparison_value_recent = create(:stock_value, stock: comparison_stock, date: 1.day.ago, close: 302.0)

        get :show, params: {
          id: stock.id,
          compare_with: comparison_stock.id,
          start_date: 2.days.ago.to_date.to_s,
          end_date: Date.current.to_s
        }

        expect(assigns(:comparison_stock_values)).to contain_exactly(comparison_value_recent)
        expect(assigns(:comparison_stock_values)).not_to include(comparison_value_old)
      end

      context "when comparison stock ID is invalid" do
        it "handles gracefully" do
          get :show, params: { id: stock.id, compare_with: 99_999 }

          expect(assigns(:comparison_stock)).to be_nil
          expect(assigns(:comparison_stock_values)).to be_nil
        end
      end
    end

    context "date parsing" do
      it "parses valid start_date" do
        get :show, params: {
          id: stock.id,
          start_date: "2025-01-01"
        }

        expect(assigns(:start_date)).to eq(Date.parse("2025-01-01"))
      end

      it "parses valid end_date" do
        get :show, params: {
          id: stock.id,
          end_date: "2025-12-31"
        }

        expect(assigns(:end_date)).to eq(Date.parse("2025-12-31"))
      end

      it "handles invalid date gracefully" do
        get :show, params: {
          id: stock.id,
          start_date: "invalid-date"
        }

        expect(assigns(:start_date)).to be_nil
      end

      it "handles blank date" do
        get :show, params: {
          id: stock.id,
          start_date: ""
        }

        expect(assigns(:start_date)).to be_nil
      end
    end

    context "price statistics" do
      it "assigns price_stats when stock has multiple values" do
        get :show, params: { id: stock.id }

        price_stats = assigns(:price_stats)
        expect(price_stats).to be_present
        expect(price_stats[:first_price]).to eq(150.0)
        expect(price_stats[:last_price]).to eq(152.0)
        expect(price_stats[:price_change]).to eq(2.0)
        expect(price_stats[:percent_change]).to be_within(0.01).of(1.33)
      end

      it "does not assign price_stats when stock has only one value" do
        single_value_stock = create(:stock)
        create(:stock_value, stock: single_value_stock, date: Date.current, close: 100.0)

        get :show, params: { id: single_value_stock.id }

        expect(assigns(:price_stats)).to be_nil
      end

      it "does not assign price_stats when stock has no values" do
        empty_stock = create(:stock)

        get :show, params: { id: empty_stock.id }

        expect(assigns(:price_stats)).to be_nil
      end

      it "handles zero first price gracefully" do
        zero_price_stock = create(:stock)
        create(:stock_value, stock: zero_price_stock, date: 2.days.ago, open: 0.0, high: 5.0, low: 0.0, close: 0.0)
        create(:stock_value, stock: zero_price_stock, date: 1.day.ago, close: 100.0)

        get :show, params: { id: zero_price_stock.id }

        price_stats = assigns(:price_stats)
        expect(price_stats[:percent_change]).to eq(0)
      end
    end
  end
end
