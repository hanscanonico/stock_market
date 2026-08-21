# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset options selects", type: :request do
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
