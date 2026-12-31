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

  describe "GET /instruments/asset_options.json" do
    it "returns values, texts and other names, the most traded first, without the excluded symbol" do
      create_most_traded
      get asset_options_instruments_path(format: :json, exclude: "AAPL")

      expect(response.parsed_body).to eq(
        [{ "value" => "ZZZ", "text" => "ZZZ (Zoo Holdings)", "aka" => "zebra ltd" },
         { "value" => "BTC", "text" => "Bitcoin (BTC)" }]
      )
      expect(response.headers["Cache-Control"]).to eq("max-age=3600, private")
    end

    it "ignores a symbol sent as a list or a hash" do
      answers = [["AAPL"], { a: "AAPL" }].map do |value|
        get asset_options_instruments_path(format: :json, exclude: value)
        response.parsed_body.pluck("value")
      end

      expect(answers).to all(contain_exactly("AAPL", "BTC"))
    end
  end

  describe "under the French prefix" do
    it "answers GET /fr/instruments/asset_options.json rather than the instrument page" do
      get "/fr/instruments/asset_options.json", params: { exclude: "AAPL" }

      expect(response.parsed_body).to eq([{ "value" => "BTC", "text" => "Bitcoin (BTC)" }])
    end

    it "answers GET /fr/investment_simulations/asset_options.json" do
      get "/fr/investment_simulations/asset_options.json"

      expect(response.parsed_body.pluck("value")).to contain_exactly("AAPL", "BTC")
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

    it "lists the assets by their ids, the most traded first", :aggregate_failures do
      create_most_traded
      get asset_options_indicator_alerts_path

      expect(response.parsed_body.pluck("text")).to eq(["ZZZ (Zoo Holdings)", "AAPL (Apple)", "Bitcoin (BTC)"])
      expect(response.parsed_body.last["value"]).to eq(crypto.id)
    end

    it "has an address for each language, as browsers keep the names for an hour", :aggregate_failures do
      create(:commodity, symbol: "GC=F", name: "Gold")

      addresses = { "en" => "Gold (GC=F)", "fr" => "Or (GC=F)" }.map do |language, name|
        post switch_locale_path(locale: language)
        get new_indicator_alert_path
        address = response.parsed_body.at_css("[data-tom-select-options-url-value]")["data-tom-select-options-url-value"]
        get address
        expect(response.parsed_body.pluck("text")).to include(name)
        address
      end
      expect(addresses.uniq.size).to eq(2)
    end
  end

  it "leaves out of the simulator's list what nobody can buy, and lists the most traded first" do
    create_most_traded
    create(:interest_rate, symbol: "^TNX")
    get asset_options_investment_simulations_path(format: :json)

    expect(response.parsed_body.pluck("value")).to eq(%w[ZZZ AAPL BTC])
  end
end
