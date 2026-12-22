# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Localized French URLs" do
  let!(:stock) { create(:stock, symbol: "EXAS", name: "Exact Sciences Corp.") }
  let(:html) { response.parsed_body }

  before do
    host! "vantage-ledger.com"
    https!
    create(:stock_value, asset: stock, date: Date.current, open: 50.0, close: 51.0)
    create(:asset_description, asset: stock, locale: "en", body: "Exact Sciences makes cancer screening tests.")
    create(:asset_description, asset: stock, locale: "fr", body: "Exact Sciences fabrique des tests de dépistage.")
  end

  def head_href(selector)
    html.at_css(selector)&.[]("href")
  end

  describe "GET /fr/instruments/:symbol" do
    before { get "/fr/instruments/EXAS" }

    it "renders the page in French" do
      expect(html.at_css("html")["lang"]).to eq("fr")
      expect(html.at_css(".asset-about h2").text).to eq("À propos d'Exact Sciences Corp.")
    end

    it "uses the French AI description as the meta description" do
      expect(html.at_css('meta[name="description"]')["content"]).to eq("Exact Sciences fabrique des tests de dépistage.")
    end

    it "points the canonical at itself" do
      expect(head_href('link[rel="canonical"]')).to eq("https://vantage-ledger.com/fr/instruments/EXAS")
    end

    it "cross-links both language versions with hreflang" do
      expect(head_href('link[rel="alternate"][hreflang="en"]')).to eq("https://vantage-ledger.com/instruments/EXAS")
      expect(head_href('link[rel="alternate"][hreflang="fr"]')).to eq("https://vantage-ledger.com/fr/instruments/EXAS")
      expect(head_href('link[rel="alternate"][hreflang="x-default"]')).to eq("https://vantage-ledger.com/instruments/EXAS")
    end

    it "declares the Open Graph locale and its alternate" do
      expect(html.at_css('meta[property="og:locale"]')["content"]).to eq("fr_FR")
      expect(html.at_css('meta[property="og:locale:alternate"]')["content"]).to eq("en_US")
    end

    it "uses the French description in the FinancialProduct JSON-LD" do
      product = html.css('script[type="application/ld+json"]').map { |s| JSON.parse(s.text) }
                    .find { |data| data["@type"] == "FinancialProduct" }
      expect(product).to include("description" => "Exact Sciences fabrique des tests de dépistage.",
                                 "url" => "https://vantage-ledger.com/fr/instruments/EXAS")
    end

    it "keeps links to other public pages in French" do
      expect(html.css("a[href]").pluck("href")).to include("/fr/instruments")
    end

    it "links to the English version" do
      link = html.at_css('a[hreflang="en"]')
      expect(link["href"]).to eq("/instruments/EXAS")
      expect(link.text.strip).to eq("English version")
    end
  end

  describe "GET /instruments/:symbol" do
    context "with a French browser" do
      before { get "/instruments/EXAS", headers: { "Accept-Language" => "fr-FR,fr;q=0.9" } }

      it "stays on the English URL without redirecting" do
        expect(response).to have_http_status(:ok)
        expect(html.at_css("html")["lang"]).to eq("en")
        expect(html.at_css('meta[name="description"]')["content"]).to eq("Exact Sciences makes cancer screening tests.")
      end

      it "offers the French version" do
        link = html.at_css('a[hreflang="fr"]')
        expect(link["href"]).to eq("/fr/instruments/EXAS")
        expect(link.text.strip).to eq("Version française")
      end
    end

    it "keeps its self-canonical and carries hreflang alternates" do
      get "/instruments/EXAS"

      expect(head_href('link[rel="canonical"]')).to eq("https://vantage-ledger.com/instruments/EXAS")
      expect(head_href('link[rel="alternate"][hreflang="fr"]')).to eq("https://vantage-ledger.com/fr/instruments/EXAS")
      expect(head_href('link[rel="alternate"][hreflang="x-default"]')).to eq("https://vantage-ledger.com/instruments/EXAS")
      expect(html.at_css('meta[property="og:locale"]')["content"]).to eq("en_US")
    end

    it "keeps generated links unprefixed" do
      get "/instruments/EXAS"

      expect(html.css("a[href]").pluck("href")).to include("/instruments")
      expect(html.css('a[href^="/fr"]').pluck("href")).to eq(["/fr/instruments/EXAS"])
    end
  end

  describe "a locale query parameter" do
    it "cannot switch an English URL to French" do
      get "/alpha-arena?locale=fr"

      expect(html.at_css("html")["lang"]).to eq("en")
    end

    it "ignores an unsupported locale" do
      get "/alpha-arena?locale=de"

      expect(response).to have_http_status(:ok)
    end
  end

  describe "other localized public pages" do
    it "serves the French home page" do
      get "/fr"

      expect(response).to have_http_status(:ok)
      expect(html.at_css("html")["lang"]).to eq("fr")
      expect(head_href('link[rel="alternate"][hreflang="en"]')).to eq("https://vantage-ledger.com/")
    end

    it "serves the French Alpha Arena" do
      get "/fr/alpha-arena"

      expect(response).to have_http_status(:ok)
      expect(head_href('link[rel="canonical"]')).to eq("https://vantage-ledger.com/fr/alpha-arena")
    end
  end

  describe "GET /fr/articles" do
    before { get "/fr/articles" }

    it "renders the index in French and links its articles under /fr" do
      expect(response).to have_http_status(:ok)
      expect(html.at_css("html")["lang"]).to eq("fr")
      expect(html.css("a[href]").pluck("href")).to include("/fr/articles/investir-en-bourse")
    end

    it "points the canonical at itself and cross-links the English version" do
      expect(head_href('link[rel="canonical"]')).to eq("https://vantage-ledger.com/fr/articles")
      expect(head_href('link[rel="alternate"][hreflang="en"]')).to eq("https://vantage-ledger.com/articles")
      expect(head_href('link[rel="alternate"][hreflang="x-default"]')).to eq("https://vantage-ledger.com/articles")
    end
  end

  describe "GET /fr/articles/:slug" do
    before { get "/fr/articles/investir-en-bourse" }

    it "renders the French text with a back link that stays in French" do
      expect(response).to have_http_status(:ok)
      expect(html.at_css("html")["lang"]).to eq("fr")
      expect(html.css('a[href="/fr/articles"]').map(&:text)).to include("← Retour aux articles")
    end

    it "points the canonical at itself and cross-links the English version" do
      expect(head_href('link[rel="canonical"]')).to eq("https://vantage-ledger.com/fr/articles/investir-en-bourse")
      expect(head_href('link[rel="alternate"][hreflang="en"]')).to eq("https://vantage-ledger.com/articles/how-to-invest-in-stocks")
    end

    it "uses the French URL in the Article JSON-LD" do
      article = html.css('script[type="application/ld+json"]').map { |s| JSON.parse(s.text) }
                    .find { |data| data["@type"] == "Article" }
      expect(article).to include("url" => "https://vantage-ledger.com/fr/articles/investir-en-bourse", "inLanguage" => "fr")
    end
  end

  describe "GET /articles/:slug" do
    context "with a French browser" do
      before { get "/articles/how-to-invest-in-stocks", headers: { "Accept-Language" => "fr-FR,fr;q=0.9" } }

      it "stays on the English text and offers the French version" do
        expect(html.at_css("html")["lang"]).to eq("en")
        expect(html.at_css('a[hreflang="fr"]')["href"]).to eq("/fr/articles/investir-en-bourse")
      end
    end
  end

  describe "routes outside the public set" do
    it "do not accept a /fr prefix", :aggregate_failures do
      %w[/fr/watchlist /fr/admin /fr/users/sign_in /fr/about /fr/up]
        .each do |path|
          get path
          expect(response).to have_http_status(:not_found), "expected #{path} to 404"
        end
    end

    it "carry no hreflang alternates" do
      get "/about"

      expect(html.at_css('link[rel="alternate"][hreflang]')).to be_nil
      expect(html.at_css("a[hreflang]")).to be_nil
    end
  end

  describe "pieces of an instrument page" do
    def rsi_title(locale)
      I18n.t("assets.show.rsi.title", locale:)
    end

    def fragment
      Nokogiri::HTML5.fragment(response.body)
    end

    def add_rsi_from(page_path, browser_locale)
      get page_path, headers: { "Accept-Language" => browser_locale }
      form = html.at_css(".indicator-picker-row[data-abbr='rsi'] form")
      fields = form.css("input[name]").to_h { |input| [input["name"], input["value"].to_s] }
      post form["action"], params: fields, headers: { "Accept-Language" => browser_locale }, as: :turbo_stream
      fragment.at_css("turbo-frame#indicator_rsi")["src"]
    end

    def remove_rsi_from(page_path, browser_locale)
      get page_path, headers: { "Accept-Language" => browser_locale }
      form = html.at_css("#indicator-pane-rsi .pane-remove-btn").ancestors("form").first
      delete form["action"], headers: { "Accept-Language" => browser_locale }, as: :turbo_stream
      fragment.at_css("#indicator-pane-rsi .pane-name").text
    end

    context "with an English page in a French browser" do
      it "loads the added indicator's controls from the English URL" do
        src = add_rsi_from("/instruments/EXAS", "fr")

        expect(src).to start_with("/instruments/EXAS/indicators/rsi")
        get src, headers: { "Accept-Language" => "fr" }
        expect(response.body).to include(rsi_title(:en))
      end

      it "compares against assets listed in English" do
        get "/instruments/EXAS", headers: { "Accept-Language" => "fr" }
        get html.at_css("[data-asset-category-filter-options-url-value]")["data-asset-category-filter-options-url-value"],
            params: { category: "all" }, headers: { "Accept-Language" => "fr" }

        expect(fragment.at_css("option[value='']").text).to eq(I18n.t("assets.show.date_filter.none", locale: :en))
      end
    end

    context "with a French page in an English browser" do
      it "loads the added indicator's controls from the French URL" do
        src = add_rsi_from("/fr/instruments/EXAS", "en")

        expect(src).to start_with("/fr/instruments/EXAS/indicators/rsi")
        get src, headers: { "Accept-Language" => "en" }
        expect(response.body).to include(rsi_title(:fr))
      end

      it "compares against assets listed in French" do
        get "/fr/instruments/EXAS", headers: { "Accept-Language" => "en" }
        get html.at_css("[data-asset-category-filter-options-url-value]")["data-asset-category-filter-options-url-value"],
            params: { category: "all" }, headers: { "Accept-Language" => "en" }

        expect(fragment.at_css("option[value='']").text).to eq(I18n.t("assets.show.date_filter.none", locale: :fr))
      end
    end

    context "with a signed-in user who saved RSI" do
      let(:user) { create(:user) }

      before do
        create(:user_chart_preference, user:, asset: stock,
                                       enabled_indicators: [{ "kind" => "rsi", "position" => 0, "params" => { "periods" => [14] } }])
        sign_in user
      end

      it "removes it from an English page in English despite a French session" do
        post switch_locale_path(locale: :fr)

        expect(remove_rsi_from("/instruments/EXAS", "fr")).to eq(rsi_title(:en))
      end

      it "removes it from a French page in French despite an English browser" do
        expect(remove_rsi_from("/fr/instruments/EXAS", "en")).to eq(rsi_title(:fr))
      end
    end

    context "with a signed-in user toggling the watchlist star" do
      let(:user) { create(:user) }

      before { sign_in user }

      def toggle_star_on(page_path, browser_locale)
        get page_path, headers: { "Accept-Language" => browser_locale }
        form = html.at_css("form:has(button.watchlist-toggle)")
        method = form.at_css("input[name='_method']")&.[]("value") || "post"
        fields = form.css("input[name]").to_h { |input| [input["name"], input["value"].to_s] }.except("_method")
        process method.to_sym, form["action"], params: fields, headers: { "Accept-Language" => browser_locale },
                                               as: :turbo_stream
        fragment.at_css("button.watchlist-toggle")["title"]
      end

      it "stars from an English page in English despite a French session" do
        post switch_locale_path(locale: :fr)

        expect(toggle_star_on("/instruments/EXAS", "fr")).to eq(I18n.t("watchlist.remove", locale: :en))
      end

      it "unstars from a French page in French despite an English browser" do
        create(:watchlist_item, user:, asset: stock)

        expect(toggle_star_on("/fr/instruments/EXAS", "en")).to eq(I18n.t("watchlist.add", locale: :fr))
      end
    end
  end

  describe "signed-in user preferring French" do
    let(:user) { create(:user) }

    before do
      sign_in user
      post switch_locale_path(locale: :fr)
    end

    it "keeps non-localized pages in French and links public pages to /fr" do
      get "/about"

      expect(html.at_css("html")["lang"]).to eq("fr")
      expect(html.css("a[href]").pluck("href")).to include("/fr/instruments")
    end
  end
end
