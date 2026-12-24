# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Assets" do
  describe "GET /instruments/:symbol" do
    let(:asset) { create(:stock, symbol: "EA", name: "Electronic Arts Inc.") }

    before do
      create(:stock_value, asset: asset, date: Date.new(2026, 8, 7), close: 200.0)
      create(:stock_value, asset: asset, date: Date.new(2026, 8, 10), open: 205.0, close: 209.7)
    end

    describe "indicator panes" do
      def pane_kinds = response.parsed_body.css(".indicator-pane").pluck("data-pane-kind")

      it "draws them in the registry order for a guest" do
        get "/instruments/EA"

        expect(pane_kinds).to eq(IndicatorConfig::REGISTRY.values.select(&:paned?).map { |config| config.kind.to_s })
        expect(response.body).not_to include("pane-sort")
      end

      context "with a saved order" do
        let(:user) { create(:user, confirmed_at: Time.current) }

        before do
          user.chart_preferences.create!(asset_id: asset.id, enabled_indicators: [
            { "kind" => "macd", "position" => 0, "params" => {} },
            { "kind" => "rsi", "position" => 1, "params" => {} }
          ])
          sign_in user
        end

        it "draws the saved panes first, in the saved order" do
          get "/instruments/EA"

          expect(pane_kinds.first(2)).to eq(%w[macd rsi])
        end

        it "adds those of the address, as a guide's link has them, once each" do
          get "/instruments/EA", params: { rsi_periods: [14], sma_periods: [200] }

          expect(response.parsed_body.css("turbo-frame[id^=indicator_]").pluck("id"))
            .to eq(%w[indicator_macd indicator_rsi indicator_sma])
        end
      end
    end

    it "dates the daily change by its session" do
      get "/instruments/EA"

      expect(response.body).to include("on Aug 10, 2026")
    end

    it "marks a rise and a fall with their own arrow, sign and colour", :aggregate_failures do
      { { close: 209.7 } => ["is-positive", "▲ +4.85%"], { close: 190.3 } => ["is-negative", "▼ -4.85%"] }.each do |bar, shown|
        asset.asset_values.last.update!(bar)
        get "/instruments/EA"

        delta = response.parsed_body.at_css(".asset-delta")
        expect([delta["class"].split.last, delta.at_css(".asset-delta-pill").text.squish]).to eq(shown)
      end
    end

    it "dates it in French on the French page" do
      get "/fr/instruments/EA"

      expect(response.body).to include("le 10 août 2026")
    end

    it "labels the price as a delayed daily close with its date" do
      get "/instruments/EA"

      meta = response.parsed_body.at_css(".asset-price-meta").text.squish
      expect(meta).to eq("Daily close, Aug 10, 2026 · may be delayed")
    end

    it "labels it in French on the French page" do
      get "/fr/instruments/EA"

      meta = response.parsed_body.at_css(".asset-price-meta").text.squish
      expect(meta).to eq("Clôture du 10 août 2026 · possiblement différée")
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

        page = response.parsed_body
        expect(page.at_css(".asset-table-price-date").text.squish).to eq("Close Aug 10, 2026")
        expect(page.at_css(".assets-table-note").text.squish)
          .to eq("Prices are daily closes and may be delayed.")
      end

      it "says so in French on the French page" do
        get "/fr/instruments"

        page = response.parsed_body
        expect(page.at_css(".asset-table-price-date").text.squish).to eq("Clôture 10 août 2026")
        expect(page.at_css(".assets-table-note").text.squish)
          .to eq("Les prix sont des clôtures quotidiennes, possiblement différées.")
      end
    end

    it "offers one category tab per asset category, and none for bonds" do
      get instruments_path

      tabs = response.parsed_body.css(".category-pills a").map { |a| a.text.strip }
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

    it "writes the count in the singular once a French search finds nothing" do
      get "/fr/instruments?search=qwerty"

      expect(response.parsed_body.at_css(".search-results-header p").text).to eq('0 actif trouvé correspondant à "qwerty"')
    end
  end
end
