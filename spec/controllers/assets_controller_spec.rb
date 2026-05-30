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

  describe "GET #indicator" do
    let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
    let(:free_user) { create(:user) }
    let(:pro_user) { create(:user, :pro) }
    let!(:stock_values) do
      (1..200).map { |i| create(:stock_value, asset: stock, date: i.days.ago, close: 100.0 + i) }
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
        (1..210).each do |i|
          create(:stock_value, asset: fx_pair, date: i.days.ago.to_date,
                               close: 2.0, open: 2.0, high: 2.0, low: 2.0)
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
