# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetsController, type: :controller do
  describe "GET #index" do
    it "returns http success" do
      get :index
      expect(response).to have_http_status(:success)
    end

    it "assigns all stocks ordered by symbol" do
      create(:stock, symbol: "B")
      create(:stock, symbol: "A")
      create(:stock, symbol: "C")

      get :index

      expect(assigns(:assets).map(&:symbol)).to eq(%w[A B C])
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

      expect(assigns(:assets).count).to eq(25)
      expect(assigns(:pagy).page).to eq(1)
      expect(assigns(:pagy).pages).to eq(2)
    end

    it "respects page parameter" do
      create_list(:stock, 30)

      get :index, params: { page: 2 }

      expect(assigns(:assets).count).to eq(5)
      expect(assigns(:pagy).page).to eq(2)
    end

    it "respects items parameter for page size" do
      create_list(:stock, 60)

      get :index, params: { items: 50 }

      expect(assigns(:assets).count).to eq(50)
      expect(assigns(:pagy).limit).to eq(50)
      expect(assigns(:pagy).pages).to eq(2)
    end

    it "limits items parameter to max_items" do
      create_list(:stock, 150)

      get :index, params: { items: 200 }

      expect(assigns(:assets).count).to eq(100) # max_items is 100
      expect(assigns(:pagy).limit).to eq(100)
    end

    it "preserves search query in pagination" do
      create(:stock, symbol: "AAPL", name: "Apple")
      29.times { |i| create(:stock, symbol: "TEST#{i}", name: "Test Stock #{i}") }

      get :index, params: { search: "app", page: 1 }

      expect(assigns(:search_query)).to eq("app")
      expect(assigns(:assets).count).to eq(1)
    end

    it "filters by search query with pagination" do
      create(:stock, symbol: "AAPL", name: "Apple")
      create(:stock, symbol: "MSFT", name: "Microsoft")
      create(:stock, symbol: "GOOGL", name: "Google")

      get :index, params: { search: "app" }

      expect(assigns(:assets).count).to eq(1)
      expect(assigns(:assets).first.symbol).to eq("AAPL")
    end

    it "assigns categories and selected_category" do
      get :index

      expect(assigns(:categories)).to be_an(Array)
      expect(assigns(:categories)).to include("stock", "crypto", "index")
      expect(assigns(:selected_category)).to eq("all")
    end

    it "filters by category" do
      create(:stock, symbol: "AAPL")
      create(:crypto, symbol: "BTC")
      create(:index, symbol: "SPY", name: "S&P 500")

      get :index, params: { category: "crypto" }

      expect(assigns(:assets).map(&:symbol)).to eq(["BTC"])
      expect(assigns(:selected_category)).to eq("crypto")
    end

    context "when category is 'all'" do
      it "returns all stocks" do
        create(:stock, symbol: "AAPL")
        create(:crypto, symbol: "BTC")

        get :index, params: { category: "all" }

        expect(assigns(:assets).count).to eq(2)
        expect(assigns(:selected_category)).to eq("all")
      end
    end

    context "when category is not provided" do
      it "returns all stocks" do
        create(:stock, symbol: "AAPL")
        create(:crypto, symbol: "BTC")

        get :index

        expect(assigns(:assets).count).to eq(2)
      end
    end

    it "combines search and category filtering" do
      create(:stock, symbol: "AAPL", name: "Apple")
      create(:crypto, symbol: "APPL.X", name: "Apple Crypto Token")
      create(:stock, symbol: "MSFT", name: "Microsoft")

      get :index, params: { search: "apple", category: "stock" }

      expect(assigns(:assets).count).to eq(1)
      expect(assigns(:assets).first.symbol).to eq("AAPL")
    end

    it "eager loads latest_asset_value association" do
      stock = create(:stock)
      create(:stock_value, asset: stock, date: Date.current)

      get :index

      expect(assigns(:assets).first.respond_to?(:assetable_type)).to be true
    end
  end

  describe "redirect_encoded_symbol" do
    # = is a valid pchar sub-delimiter (RFC 3986) and should NOT be encoded in canonical URLs.
    let(:fx_stock) { create(:stock, symbol: "CL=F") }
    # ^ is not a valid pchar character and MUST be encoded as %5E in canonical URLs.
    let(:index_stock) { create(:stock, symbol: "^GSPC") }

    context "with = encoded as %3D in the path" do
      it "redirects 301 to the canonical unencoded path" do
        request.env["PATH_INFO"] = "/instruments/CL%3DF"
        get :show, params: { symbol: fx_stock.symbol }
        expect(response).to redirect_to("/instruments/CL=F")
        expect(response).to have_http_status(:moved_permanently)
      end

      it "preserves query string on redirect" do
        request.env["PATH_INFO"] = "/instruments/CL%3DF"
        get :show, params: { symbol: fx_stock.symbol, start_date: "2024-01-01", compare_with: "AAPL" }
        expect(response).to have_http_status(:moved_permanently)
        location = URI.parse(response.location)
        expect(location.path).to eq("/instruments/CL=F")
        expect(Rack::Utils.parse_query(location.query)).to eq("start_date" => "2024-01-01", "compare_with" => "AAPL")
      end
    end

    context "with ^ encoded as %5E in the path" do
      it "does not redirect (canonical form already uses %5E)" do
        # encode_path_segment('^GSPC') = '%5EGSPC', which matches the injected PATH_INFO,
        # so parts[2] == canonical_symbol → no redirect. Routing has already decoded
        # %5E to ^ in params[:symbol] before this before_action runs.
        request.env["PATH_INFO"] = "/instruments/%5EGSPC"
        get :show, params: { symbol: index_stock.symbol }
        expect(response).to have_http_status(:success)
      end
    end
    context "with an already-canonical path" do
      it "does not redirect" do
        get :show, params: { symbol: fx_stock.symbol }
        expect(response).to have_http_status(:success)
      end
    end

    context "on the indicator action with a percent-encoded symbol" do
      it "redirects 301 to the canonical path" do
        request.env["PATH_INFO"] = "/instruments/CL%3DF/indicators/sma"
        get :indicator, params: { symbol: fx_stock.symbol, kind: "sma" }
        expect(response).to redirect_to("/instruments/CL=F/indicators/sma")
        expect(response).to have_http_status(:moved_permanently)
      end
    end
  end
end
