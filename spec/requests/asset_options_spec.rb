# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset options selects" do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple") }
  let!(:crypto) { create(:crypto, symbol: "BTC", name: "Bitcoin") }

  # Last by its symbol and by its name, and the most traded of the three.
  def create_most_traded
    create(:stock, symbol: "ZZZ", name: "Zebra Ltd", custom_name: "Zoo Holdings").tap { |zebra| trade(zebra, volume: 9_000) }
    trade(stock, volume: 1_000)
  end

  def trade(asset, volume:) = seed_asset_values(asset, [1.day.ago.to_date]) { { close: 100, volume: volume } }

  def select_box(id) = Capybara.string(response.body).find("select##{id}")
  def options(id) = select_box(id).all("option").map(&:text).compact_blank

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

    it "keeps the chosen comparison and lists the most traded first", :aggregate_failures do
      create_most_traded
      get asset_options_instruments_path(category: "all", comparison_selected: "BTC")

      expect(select_box("compare_with").find("option[selected]").text).to eq("Bitcoin (BTC)")
      expect(options("compare_with")).to eq(["None", "ZZZ (Zoo Holdings)", "AAPL (Apple)", "Bitcoin (BTC)"])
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
    it "returns values, texts and other names, the most traded first, without the excluded symbol" do
      create_most_traded
      get asset_options_instruments_path(format: :json, exclude: "AAPL")

      expect(response.parsed_body).to eq(
        [{ "value" => "ZZZ", "text" => "ZZZ (Zoo Holdings)", "aka" => "zebra ltd" },
         { "value" => "BTC", "text" => "Bitcoin (BTC)" }]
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

      expect(response.parsed_body).to eq([{ "value" => "BTC", "text" => "Bitcoin (BTC)" }])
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

    before { create(:stock_value, asset: stock) }

    def comparison_select = response.parsed_body.at_css("select#compare_with")

    it "leaves the other assets out of the select's initial HTML" do
      get instrument_path(symbol: stock.symbol)

      expect(comparison_select.css("option").map(&:text)).to eq(["None"])
    end

    it "points the select at the JSON options, excluding the page's own asset" do
      get instrument_path(symbol: stock.symbol)

      expect(comparison_select["data-tom-select-options-url-value"])
        .to eq(asset_options_instruments_path(format: :json, exclude: stock.symbol))
    end

    it "keeps only the active comparison in the initial HTML", :aggregate_failures do
      get instrument_path(symbol: stock.symbol, compare_with: msft.symbol)

      expect(comparison_select.at_css("option[selected]").text).to eq("MSFT (Microsoft)")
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

    it "keeps the chosen instrument and lists the most traded first", :aggregate_failures do
      create_most_traded
      get asset_options_indicator_alerts_path(category: "all", selected: crypto.id)

      expect(select_box("indicator_alert_asset_id").find("option[selected]").text).to eq("Bitcoin (BTC)")
      expect(options("indicator_alert_asset_id")).to eq(["Choose an asset", "ZZZ (Zoo Holdings)", "AAPL (Apple)", "Bitcoin (BTC)"])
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

    it "keeps both chosen instruments and lists the names in order", :aggregate_failures do
      create(:stock, symbol: "ZZZ", name: "Zebra Ltd", custom_name: "Aardvark Holdings")
      get asset_options_investment_simulations_path(category: "all", selected: "AAPL", comparison_selected: "BTC")

      expect(select_box("asset_symbol").find("option[selected]").text).to eq("Apple")
      expect(select_box("comparison_asset_symbol").find("option[selected]").text).to eq("Bitcoin")
      expect(options("asset_symbol")).to eq(["Choose an asset...", "Aardvark Holdings", "Apple", "Bitcoin"])
    end
  end
end
