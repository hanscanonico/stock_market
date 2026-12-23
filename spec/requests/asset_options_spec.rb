# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset options selects" do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple") }
  let!(:crypto) { create(:crypto, symbol: "BTC", name: "Bitcoin") }

  describe "GET /instruments/asset_options" do
    it "lists every asset for the \"all\" category" do
      get asset_options_instruments_path(category: "all")

      expect(response.body).to include("AAPL").and include("BTC")
    end

    it "restricts the list to the requested category" do
      get asset_options_instruments_path(category: "crypto")

      expect(response.body).to include("BTC")
      expect(response.body).not_to include("AAPL")
    end

    it "drops the excluded symbol" do
      get asset_options_instruments_path(exclude: "AAPL")

      expect(response.body).to include("BTC")
      expect(response.body).not_to include("AAPL")
    end

    it "ignores a value sent as a list or a hash", :aggregate_failures do
      [["AAPL"], { a: "AAPL" }].each do |value|
        get asset_options_instruments_path(category: value, exclude: value, comparison_selected: value)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("AAPL").and include("BTC")
        expect(response.body).not_to include("selected")
      end
    end
  end

  describe "GET /instruments/asset_options.json" do
    before { create(:stock, symbol: "ZZZ", name: "Aardvark Ltd", custom_name: "Zebra Holdings") }

    it "returns value and text pairs in the order of the names shown, without the excluded symbol" do
      get asset_options_instruments_path(format: :json, exclude: "AAPL")

      expect(response.parsed_body).to eq(
        [{ "value" => "BTC", "text" => "Bitcoin" }, { "value" => "ZZZ", "text" => "Zebra Holdings" }]
      )
    end
  end

  describe "under the French prefix" do
    it "answers GET /fr/instruments/asset_options rather than the instrument page" do
      get "/fr/instruments/asset_options", params: { category: "crypto" }

      expect(response).to have_http_status(:ok)
      expect(Capybara.string(response.body)).to have_css("select#compare_with option", text: "Bitcoin")
    end

    it "answers GET /fr/instruments/asset_options.json rather than the instrument page" do
      get "/fr/instruments/asset_options.json", params: { category: "crypto" }

      expect(response.parsed_body).to eq([{ "value" => "BTC", "text" => "Bitcoin" }])
    end

    it "answers GET /fr/investment_simulations/asset_options" do
      get "/fr/investment_simulations/asset_options", params: { category: "crypto" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("BTC")
    end
  end

  it "keeps both asset_options paths out of crawlers' reach in both languages" do
    rules = RobotsTxtController::RULES.readlines(chomp: true)

    expect(rules).to include("Disallow: /instruments/asset_options", "Disallow: /fr/instruments/asset_options",
                             "Disallow: /investment_simulations/asset_options",
                             "Disallow: /fr/investment_simulations/asset_options")
  end

  describe "the comparison select on GET /instruments/:symbol" do
    let!(:msft) { create(:stock, symbol: "MSFT", name: "Microsoft") }

    it "leaves the other assets out of the select's initial HTML", :aggregate_failures do
      get instrument_path(symbol: stock.symbol)

      select = Capybara.string(response.body).find("select#compare_with")
      expect(select).to have_no_text("Bitcoin")
      expect(select).to have_no_text("Microsoft")
    end

    it "points the select at the JSON options, excluding the page's own asset" do
      get instrument_path(symbol: stock.symbol)

      select = Capybara.string(response.body).find("select#compare_with")
      expect(select["data-tom-select-options-url-value"])
        .to eq(asset_options_instruments_path(format: :json, exclude: stock.symbol))
    end

    it "keeps only the active comparison in the initial HTML", :aggregate_failures do
      get instrument_path(symbol: stock.symbol, compare_with: msft.symbol)

      select = Capybara.string(response.body).find("select#compare_with")
      expect(select.find("option[selected]").text).to eq("Microsoft")
      expect(response.body).not_to include("Bitcoin")
    end
  end

  describe "GET /indicator_alerts/asset_options" do
    before { sign_in create(:user) }

    it "lists every asset for the \"all\" category" do
      get asset_options_indicator_alerts_path(category: "all")

      expect(response.body).to include("AAPL").and include("BTC")
    end

    it "restricts the list to the requested category" do
      get asset_options_indicator_alerts_path(category: "crypto")

      expect(response.body).to include("BTC")
      expect(response.body).not_to include("AAPL")
    end
  end

  describe "GET /investment_simulations/asset_options" do
    it "lists every asset for the \"all\" category" do
      get asset_options_investment_simulations_path(category: "all")

      expect(response.body).to include("AAPL").and include("BTC")
    end

    it "restricts the list to the requested category" do
      get asset_options_investment_simulations_path(category: "crypto")

      expect(response.body).to include("BTC")
      expect(response.body).not_to include("AAPL")
    end
  end
end
