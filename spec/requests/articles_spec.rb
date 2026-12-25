# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Articles" do
  include ActiveSupport::Testing::TimeHelpers

  let(:site) { "https://vantage-ledger.com" }

  def json_ld
    response.parsed_body.css('script[type="application/ld+json"]').map { |script| JSON.parse(script.text) }
  end

  describe "GET /articles" do
    it "lists every article under its topic" do
      get articles_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Investing basics", "Technical analysis")
      expect(response.body).to include(*Article.all.map { |article| %(href="#{article.path(:en)}") })
    end

    it "describes the list as a collection for search engines" do
      get articles_path

      expect(json_ld).to include(hash_including("@type" => "CollectionPage"))
    end

    it "serves the French index under /fr with French slugs" do
      get "/fr/articles"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Guides d&#39;investissement", 'href="/fr/articles/investir-en-bourse"')
    end
  end

  describe "GET /articles/:slug" do
    let(:article) { Article.find("sp-500-historical-returns") }

    it "renders the article under its English slug" do
      get "/articles/how-to-invest-in-stocks"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("<h1 class=\"article-title\">How to Invest in Stocks")
    end

    it "points hreflang alternates at each language's own slug" do
      get "/articles/how-to-invest-in-stocks"

      expect(response.body).to include(
        %(<link rel="canonical" href="#{site}/articles/how-to-invest-in-stocks">),
        %(<link rel="alternate" hreflang="fr" href="#{site}/fr/articles/investir-en-bourse">),
        %(<link rel="alternate" hreflang="x-default" href="#{site}/articles/how-to-invest-in-stocks">)
      )
    end

    it "marks the page as an article with its dates" do
      get "/articles/sp-500-historical-returns"

      expect(response.body).to include('<meta property="og:type" content="article">',
                                       %(<meta property="article:modified_time" content="#{article.updated_on.iso8601}">))
    end

    it "emits Article and BreadcrumbList structured data" do
      get "/articles/sp-500-historical-returns"

      expect(json_ld).to include(
        hash_including("@type" => "Article", "datePublished" => article.published_on.iso8601, "inLanguage" => "en",
                       "mainEntityOfPage" => { "@type" => "WebPage",
                                               "@id" => "#{site}/articles/sp-500-historical-returns" }),
        hash_including("@type" => "BreadcrumbList")
      )
    end

    it "shows the S&P 500 year by year in dollars and in euros, in both languages", :aggregate_failures do
      days = [Date.new(2013, 12, 31), Date.new(2014, 12, 31)]
      seed_asset_values(create(:index, symbol: "^SP500TR"), days) { |_, i| { close: [3315.59, 3769.44][i] } }
      seed_asset_values(create(:foreign_exchange, symbol: "EURUSD=X"), days) { |_, i| { close: [1.3810, 1.2162][i] } }

      { "/articles/sp-500-historical-returns" => ["In euros", "2014 +13.7% +29.1%"],
        "/fr/articles/performance-sp500-historique" => ["En euros", "2014 +13,7 % +29,1 %"] }.each do |path, (heading, row)|
        get path
        table = response.parsed_body.css("table").find { |element| element.text.include?(heading) }

        expect(table.css("tbody tr").map { |line| line.text.squish }).to eq([row])
      end
    end

    it "writes the pairs of the forex guide down to the pip, in both languages", :aggregate_failures do
      travel_to(Time.utc(2026, 6, 2, 12))
      days = [Date.new(2025, 6, 1), Date.new(2026, 6, 1)]
      { "EURUSD=X" => ["USD", [1.0481, 1.0681]], "USDJPY=X" => ["JPY", [160.33, 160.35]] }.each do |symbol, (currency, closes)|
        pair = create(:foreign_exchange, symbol: symbol, currency: currency)
        seed_asset_values(pair, days) { |_, i| { close: closes[i] } }
      end

      { "/articles/forex-for-beginners" => ["1.0681 Close Jun 1 1.0481 1.0481 – 1.0681", "160.35 Close Jun 1 160.33 160.33 – 160.35"],
        "/fr/articles/forex-debutant" => ["1,0681 Clôture 1er juin 1,0481 1,0481 – 1,0681", "160,35 Clôture 1er juin 160,33 160,33 – 160,35"] }.each do |path, levels|
        get path

        rows = response.parsed_body.css(".article-data tbody tr")
        expect(rows.map { |row| row.css("td").map { |cell| cell.text.squish }.join(" ") }).to eq(levels)
      end
    end

    it "emits FAQPage structured data matching the visible FAQ" do
      get "/articles/rsi-indicator"

      faq = json_ld.find { |schema| schema["@type"] == "FAQPage" }
      document = response.parsed_body
      visible = document.css("h2#faq ~ h3").map { |heading| [heading.text.squish, heading.next_element.text.squish] }
      expect(faq["mainEntity"].map { |entry| [entry["name"], entry.dig("acceptedAnswer", "text")] }).to eq(visible)
      expect(faq["mainEntity"].first).to include("@type" => "Question",
                                                 "name" => "What is a good RSI to buy?")
    end

    it "emits the French FAQ on the French article" do
      get "/fr/articles/indicateur-rsi"

      faq = json_ld.find { |schema| schema["@type"] == "FAQPage" }
      expect(faq).to include("inLanguage" => "fr")
      expect(faq["mainEntity"].first["name"]).to eq("À quel niveau de RSI faut-il acheter ?")
    end

    context "with an article without an FAQ" do
      before do
        allow(ArticleBody).to receive(:new).and_wrap_original do |original, html|
          original.call(html.to_s.sub(/<h2 id="faq">.*/m, ""))
        end
      end

      it "emits no FAQPage structured data" do
        get "/articles/rsi-indicator"

        expect(response).to have_http_status(:ok)
        expect(json_ld.pluck("@type")).not_to include("FAQPage")
      end
    end

    it "links the language switcher straight to the French slug" do
      get "/articles/how-to-invest-in-stocks"

      switcher = response.parsed_body.at_css('footer a[hreflang="fr"]')
      expect(switcher["href"]).to eq("/fr/articles/investir-en-bourse")
    end

    it "permanently redirects a former French slug on the English site" do
      get "/articles/investir-en-bourse"

      expect(response).to redirect_to("/articles/how-to-invest-in-stocks")
      expect(response).to have_http_status(:moved_permanently)
    end

    it "permanently redirects an English slug on the French site" do
      get "/fr/articles/how-to-invest-in-stocks"

      expect(response).to redirect_to("/fr/articles/investir-en-bourse")
      expect(response).to have_http_status(:moved_permanently)
    end

    it "renders the French article in French" do
      get "/fr/articles/investir-en-bourse"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("<html lang=\"fr\">", "← Retour aux articles")
    end

    context "with an unknown slug" do
      it "says that the page doesn't exist", :aggregate_failures do
        get "/articles/unknown-article"

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body.at_css("h1").text).to eq("This page doesn't exist")
      end
    end
  end

  describe "every article" do
    it "renders in every language without live data, with tables a keyboard and a screen reader can use", :aggregate_failures do
      Article.all.product(I18n.available_locales).each do |article, locale|
        get article.path(locale)

        expect(response).to have_http_status(:ok), "#{article.id} [#{locale}] returned #{response.status}"
        expect(faults(response.parsed_body)).to be_empty, "#{article.id} [#{locale}]: #{faults(response.parsed_body)}"
      end
    end

    # Tables out of a keyboard's reach, names given twice and headings without text.
    def faults(html)
      frames = html.css(".article-table-wrap")
      names = frames.css("[tabindex='0'][role][aria-label]").to_set { |frame| frame["aria-label"] }
      (frames.size == names.size ? [] : [names]) + frames.css("th").select { |header| header.text.blank? }
    end
  end
end
