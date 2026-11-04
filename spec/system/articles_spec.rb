# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Articles", type: :system do
  before do
    driven_by(:rack_test)
  end

  it "reaches the articles from the navbar" do
    visit root_path

    expect(page).to have_link("Articles", href: articles_path)
  end

  describe "article index" do
    it "groups the articles by topic with a jump link to each topic" do
      visit articles_path

      expect(page).to have_css("h2.articles-section-title", text: "Technical analysis")
      expect(page).to have_link("Technical analysis", href: "#technical-analysis")
    end

    it "links each card title to its article" do
      visit articles_path
      click_link "RSI Indicator: How to Use the Relative Strength Index"

      expect(page).to have_css("h1", text: "RSI Indicator Explained")
    end
  end

  describe "article page" do
    let(:sp500) { create(:index, symbol: "^SP500TR", name: "S&P 500 with dividends reinvested") }

    before do
      dates = (Date.current.years_ago(2)..Date.current).select(&:on_weekday?)
      seed_asset_values(sp500, dates) { |_date, i| { close: 1_000.0 + i } }
    end

    it "puts the key takeaways and a table of contents above the body" do
      visit article_path("sp-500-historical-returns")

      expect(page).to have_css(".article-header + .article-content .article-takeaways")
      expect(page).to have_link("What the S&P 500 is", href: "#what-the-s-p-500-is")
    end

    it "computes live tables from the price history" do
      visit article_path("sp-500-historical-returns")

      expect(page).to have_css("figure.article-data table.article-table", text: "S&P 500 with dividends reinvested")
    end

    it "links the instruments it names and the related articles" do
      visit article_path("sp-500-historical-returns")

      within(".article-instruments") { expect(page).to have_link(href: instrument_path("^SP500TR")) }
      within(".article-related") { expect(page).to have_link("Stock Market Crashes: History and Recovery Times") }
    end

    it "switches to the French article from the footer" do
      visit article_path("sp-500-historical-returns")
      click_link "Version française"

      expect(page).to have_current_path("/fr/articles/performance-sp500-historique")
      expect(page).to have_link("← Retour aux articles", href: "/fr/articles")
    end
  end
end
