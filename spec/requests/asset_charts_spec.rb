# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Instrument chart data" do
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:comparison_asset) { create(:stock, symbol: "MSFT", name: "Microsoft Corporation", currency: "USD") }
  let(:dates) { [3.years.ago.to_date, 2.days.ago.to_date, 1.day.ago.to_date] }

  before do
    seed_asset_values(stock, dates) { |_date, i| { close: 150.0 + i } }
    seed_asset_values(comparison_asset, dates) { |_date, i| { close: 300.0 + i } }
    fx_pair = create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
    seed_asset_values(fx_pair, dates) { { close: 2.0 } }
  end

  def chart_json
    response.parsed_body.deep_symbolize_keys
  end

  describe "GET /instruments/:symbol/chart" do
    it "returns the price series as JSON, kept out of search indexes", :aggregate_failures do
      get chart_instrument_path(stock.symbol)

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/json")
      expect(response.headers["X-Robots-Tag"]).to eq("noindex")
      expect(chart_json[:labels]).to eq(dates.map(&:iso8601))
      expect(chart_json[:datasets].map { |d| [d[:label], d[:data]] }).to eq([["Apple Inc.", %w[150.0 151.0 152.0]]])
    end

    it "adds the opening price and the range of each day, for candles", :aggregate_failures do
      { "USD" => [[100.0, 95.0, 150.0], [100.0, 95.0, 151.0]], "EUR" => [[50.0, 47.5, 75.0], [50.0, 47.5, 75.5]] }.each do |currency, candles|
        get chart_instrument_path(stock.symbol, candles: 1, display_currency: currency, end_date: dates.second.iso8601)

        expect(chart_json[:datasets].sole[:candles]).to eq(candles)
      end
      expect(chart_json[:datasets].sole[:data]).to eq(%w[75.0 75.5])
    end

    it "serves the French route too" do
      get "/fr/instruments/AAPL/chart"

      expect(chart_json[:datasets].first[:data]).to eq(%w[150.0 151.0 152.0])
    end

    it "matches the series the chart window builds for the same params", :aggregate_failures do
      params = { start_date: 3.days.ago.to_date.iso8601, compare_with: "MSFT", display_currency: "EUR" }
      page_params = ActionController::Parameters.new(symbol: "AAPL", **params).permit(:symbol, *params.keys)
      expected = Assets::ChartWindow.resolve(params: page_params).chart_data

      get chart_instrument_path(stock.symbol, **params)

      expect(chart_json).to eq(JSON.parse(expected.to_json, symbolize_names: true))
      expect(chart_json[:datasets].size).to eq(2)
    end

    it "reads only the two columns it draws, for the instrument and the one it is compared with", :aggregate_failures do
      built = 0
      count = ->(*, payload) { built += payload[:record_count] if payload[:class_name] == "Assets::Value" }

      ActiveSupport::Notifications.subscribed(count, "instantiation.active_record") do
        get chart_instrument_path(stock.symbol, start_date: 3.days.ago.to_date.iso8601, compare_with: "MSFT")
      end

      expect(built).to eq(0)
      expect(chart_json[:labels]).to eq(dates.last(2).map(&:iso8601))
      expect(chart_json[:datasets].map { |d| d[:data].last }).to eq([0.66, 0.33])
    end

    context "with a comparison in the assets' own currencies" do
      before { allow(Currencies::AvailableTargetsService).to receive(:with_coverage).and_call_original }

      it "reads no exchange-rate dates" do
        get chart_instrument_path(stock.symbol, start_date: 3.days.ago.to_date.iso8601, compare_with: "MSFT")

        expect(Currencies::AvailableTargetsService).not_to have_received(:with_coverage)
      end
    end

    it "converts to the requested display currency" do
      get chart_instrument_path(stock.symbol, display_currency: "EUR")

      expect(chart_json[:datasets].first[:data]).to eq(%w[75.0 75.5 76.0])
    end

    it "redirects an encoded symbol to its canonical chart path" do
      create(:commodity, symbol: "CL=F")

      get "/instruments/CL%3DF/chart?start_date=2024-01-01"

      expect(response).to have_http_status(:moved_permanently)
      expect(response.location).to end_with("/instruments/CL=F/chart?start_date=2024-01-01")
    end

    it "returns not found for an unknown symbol" do
      get "/instruments/NOPE/chart"

      expect(response).to have_http_status(:not_found)
    end

    it "is disallowed in robots.txt for both locales" do
      rules = RobotsTxtController::RULES.read

      expect(rules).to include("Disallow: /instruments/*/chart\n", "Disallow: /fr/instruments/*/chart\n")
    end
  end

  describe "GET /instruments/:symbol" do
    def chart
      get instrument_path(stock.symbol, start_date: dates.second.iso8601, compare_with: "MSFT")
      response.parsed_body.at_css("[data-controller~='stock-chart']")
    end

    it "sends the days of a short period with the page", :aggregate_failures do
      expect(JSON.parse(chart["data-stock-chart-data-value"])["labels"].first).to eq(dates.second.iso8601)
      expect(chart["data-stock-chart-url-value"]).to be_nil
    end

    it "points the chart of a longer one at the endpoint, with the page's own params", :aggregate_failures do
      stub_const("Assets::ShowPage::DAYS_IN_PAGE", 1)

      expect(chart["data-stock-chart-data-value"]).to be_nil
      expect(chart["data-stock-chart-url-value"])
        .to eq(chart_instrument_path(stock.symbol, start_date: dates.second.iso8601, compare_with: "MSFT"))
    end
  end
end
