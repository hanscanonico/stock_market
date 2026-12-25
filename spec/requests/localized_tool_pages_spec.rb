# frozen_string_literal: true

require "rails_helper"

RSpec.describe "French tool and support pages" do
  let(:html) { response.parsed_body }

  before do
    host! "vantage-ledger.com"
    https!
  end

  def head_href(selector)
    html.at_css(selector)&.[]("href")
  end

  {
    "/screeners" => "/fr/screeners",
    "/movers" => "/fr/movers",
    "/markets-today" => "/fr/markets-today",
    "/stock-splits" => "/fr/stock-splits",
    "/cac-40-stocks" => "/fr/cac-40-stocks",
    "/largest-etfs" => "/fr/largest-etfs",
    "/sp-500-sectors" => "/fr/sp-500-sectors",
    "/stocks" => "/fr/stocks",
    "/stocks/semiconductors" => "/fr/stocks/semiconductors",
    "/etfs" => "/fr/etfs",
    "/etfs/dividend" => "/fr/etfs/dividend",
    "/most-volatile-stocks" => "/fr/most-volatile-stocks",
    "/us-stocks-in-euros" => "/fr/us-stocks-in-euros",
    "/sp-500-in-pounds" => "/fr/sp-500-in-pounds",
    "/biggest-stock-moves" => "/fr/biggest-stock-moves",
    "/index-statistics" => "/fr/index-statistics",
    "/holding-periods" => "/fr/holding-periods",
    "/monthly-investing-results" => "/fr/monthly-investing-results",
    "/monthly-investing-day" => "/fr/monthly-investing-day",
    "/bear-markets" => "/fr/bear-markets",
    "/stock-market-corrections" => "/fr/stock-market-corrections",
    "/intra-year-declines" => "/fr/intra-year-declines",
    "/golden-death-crosses" => "/fr/golden-death-crosses",
    "/record-highs" => "/fr/record-highs",
    "/returns-by-month" => "/fr/returns-by-month",
    "/returns-by-quarter" => "/fr/returns-by-quarter",
    "/sell-in-may" => "/fr/sell-in-may",
    "/returns-by-weekday" => "/fr/returns-by-weekday",
    "/turn-of-the-month" => "/fr/turn-of-the-month",
    "/next-year-returns" => "/fr/next-year-returns",
    "/january-barometer" => "/fr/january-barometer",
    "/january-effect" => "/fr/january-effect",
    "/triple-witching-days" => "/fr/triple-witching-days",
    "/clock-changes" => "/fr/clock-changes",
    "/market-dates" => "/fr/market-dates",
    "/super-bowl-indicator" => "/fr/super-bowl-indicator",
    "/presidential-cycle" => "/fr/presidential-cycle",
    "/stocks-by-president" => "/fr/stocks-by-president",
    "/cac-40-elections" => "/fr/cac-40-elections",
    "/fed-decision-days" => "/fr/fed-decision-days",
    "/ecb-decision-days" => "/fr/ecb-decision-days",
    "/market-milestones" => "/fr/market-milestones",
    "/latest-sessions" => "/fr/latest-sessions",
    "/best-and-worst-days" => "/fr/best-and-worst-days",
    "/winning-and-losing-streaks" => "/fr/winning-and-losing-streaks",
    "/big-daily-moves" => "/fr/big-daily-moves",
    "/when-stocks-fall" => "/fr/when-stocks-fall",
    "/stock-alerts" => "/fr/stock-alerts",
    "/investment_simulations" => "/fr/investment_simulations",
    "/support" => "/fr/support",
    "/articles" => "/fr/articles",
    "/articles/how-to-invest-in-stocks" => "/fr/articles/investir-en-bourse"
  }.each do |english_path, french_path|
    describe "GET #{french_path}" do
      before { get french_path }

      it "renders in French with a self canonical" do
        expect(response).to have_http_status(:ok)
        expect(html.at_css("html")["lang"]).to eq("fr")
        expect(head_href('link[rel="canonical"]')).to eq("https://vantage-ledger.com#{french_path}")
      end

      it "cross-links both language versions with hreflang" do
        expect(head_href('link[rel="alternate"][hreflang="en"]')).to eq("https://vantage-ledger.com#{english_path}")
        expect(head_href('link[rel="alternate"][hreflang="fr"]')).to eq("https://vantage-ledger.com#{french_path}")
        expect(head_href('link[rel="alternate"][hreflang="x-default"]'))
          .to eq("https://vantage-ledger.com#{english_path}")
      end
    end

    describe "GET #{english_path}" do
      context "with a French Accept-Language header" do
        before { get english_path, headers: { "Accept-Language" => "fr" } }

        it "stays in English" do
          expect(html.at_css("html")["lang"]).to eq("en")
        end
      end
    end
  end

  describe "the simulator's asset selects" do
    before { create(:stock, symbol: "AAPL", name: "Apple") }

    def asset_select_label(page_path, browser_locale)
      get page_path, headers: { "Accept-Language" => browser_locale }
      options_url = html.at_css("[data-asset-category-filter-options-url-value]")["data-asset-category-filter-options-url-value"]
      get options_url, params: { category: "all" }, headers: { "Accept-Language" => browser_locale }
      Nokogiri::HTML5.fragment(response.body).at_css("label[for='asset_symbol']").text
    end

    context "with an English page in a French browser" do
      it "comes back in English" do
        expect(asset_select_label("/investment_simulations", "fr"))
          .to eq(I18n.t("investment_simulations.form.select_asset", locale: :en))
      end
    end

    context "with a French page in an English browser" do
      it "comes back in French" do
        expect(asset_select_label("/fr/investment_simulations", "en"))
          .to eq(I18n.t("investment_simulations.form.select_asset", locale: :fr))
      end
    end
  end
end
