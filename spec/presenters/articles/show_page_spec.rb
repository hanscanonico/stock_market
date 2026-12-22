# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::ShowPage do
  subject(:page) { described_class.build(article: Article.find("sp-500-historical-returns")) }

  describe "#instruments" do
    it "lists the article's instruments that exist, in the article's order" do
      create(:stock, symbol: "VOO", name: "Vanguard S&P 500 ETF")
      create(:index, symbol: "^GSPC", name: "S&P 500")

      expect(page.instruments.map(&:symbol)).to eq(["^GSPC", "VOO"])
    end
  end

  describe "#date_label" do
    it "calls a revised article updated" do
      expect(page.date_label).to eq("Updated")
    end

    it "calls an untouched article published" do
      untouched = Article.all.find { |article| article.updated_on == article.published_on }

      expect(described_class.build(article: untouched).date_label).to eq("Published")
    end
  end

  describe "#breadcrumb_schema" do
    it "walks from the home page through the articles index to the article" do
      items = page.breadcrumb_schema["itemListElement"]

      expect(items.pluck("item")).to eq(["https://vantage-ledger.com/", "https://vantage-ledger.com/articles",
                                         "https://vantage-ledger.com/articles/sp-500-historical-returns"])
    end

    it "uses French URLs in French" do
      items = I18n.with_locale(:fr) { page.breadcrumb_schema["itemListElement"] }

      expect(items.last["item"]).to eq("https://vantage-ledger.com/fr/articles/performance-sp500-historique")
    end
  end

  describe "#article_schema" do
    it "dates the article and names the site as author and publisher" do
      expect(page.article_schema).to include("datePublished" => "2026-03-18", "dateModified" => Article.find("sp-500-historical-returns").updated_on.iso8601,
                                             "author" => hash_including("name" => "VantageLedger"),
                                             "publisher" => hash_including("logo" => hash_including("@type" => "ImageObject")))
    end
  end
end
