# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Assets", type: :request do
  describe "GET /instruments/:symbol" do
    let(:asset) { create(:stock, symbol: "EA", name: "Electronic Arts Inc.") }

    before { create(:stock_value, asset: asset, date: Date.new(2026, 8, 10), open: 200.0, close: 209.7) }

    it "dates the daily change by its session rather than calling it the past 24 hours" do
      get "/instruments/EA"

      expect(response.body).to include("on Aug 10, 2026")
      expect(response.body).not_to include("past 24 hours")
    end

    it "dates it in French on the French page" do
      get "/fr/instruments/EA"

      expect(response.body).to include("le 10 août 2026")
    end

    it "labels the price as a delayed daily close with its date" do
      get "/instruments/EA"

      meta = Nokogiri::HTML(response.body).at_css(".asset-price-meta").text.squish
      expect(meta).to eq("Daily close, Aug 10, 2026 · Yahoo Finance data, may be delayed")
    end

    it "labels it in French on the French page" do
      get "/fr/instruments/EA"

      meta = Nokogiri::HTML(response.body).at_css(".asset-price-meta").text.squish
      expect(meta).to eq("Clôture du 10 août 2026 · données Yahoo Finance, possiblement différées")
    end
  end

  describe "GET /instruments" do
    context "with a priced asset" do
      before do
        asset = create(:stock, symbol: "EA", name: "Electronic Arts Inc.")
        create(:stock_value, asset: asset, date: Date.new(2026, 8, 10), open: 200.0, close: 209.7)
      end

      it "dates each price as a daily close and says the data may be delayed" do
        get instruments_path

        page = Nokogiri::HTML(response.body)
        expect(page.at_css(".asset-table-price-date").text.squish).to eq("Close Aug 10, 2026")
        expect(page.at_css(".assets-table-note").text.squish)
          .to eq("Prices are daily closes from Yahoo Finance and may be delayed.")
      end

      it "says so in French on the French page" do
        get "/fr/instruments"

        page = Nokogiri::HTML(response.body)
        expect(page.at_css(".asset-table-price-date").text.squish).to eq("Clôture 10 août 2026")
        expect(page.at_css(".assets-table-note").text.squish)
          .to eq("Les prix sont des clôtures quotidiennes de Yahoo Finance, possiblement différées.")
      end
    end

    it "offers one category tab per asset category, and none for bonds" do
      get instruments_path

      tabs = Nokogiri::HTML(response.body).css(".category-pills a").map { |a| a.text.strip }
      expect(tabs).to eq(%w[All Stocks Crypto Indices Forex Commodities Rates ETFs])
    end

    it "sends an old link to a retired category to the full listing for good" do
      get "/?category=bond"

      expect(response).to have_http_status(:moved_permanently)
      expect(response).to redirect_to(instruments_path)
    end

    it "keeps the search and the French locale on that redirect" do
      get "/fr/instruments?category=bond&search=apple"

      expect(response).to redirect_to("/fr/instruments?search=apple")
    end

    it "counts every search match, not just the first page" do
      30.times { |n| create(:stock, name: "Zeta Holdings #{n}") }

      get instruments_path(search: "Zeta Holdings")

      expect(response.body).to include(
        ERB::Util.html_escape(
          I18n.t("assets.index.search.results", count: 30, query: "Zeta Holdings")
        )
      )
    end
  end
end
