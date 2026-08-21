# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Articles", type: :system do
  before do
    driven_by(:rack_test)
  end

  describe "navbar" do
    it "shows the Articles link" do
      visit root_path
      expect(page).to have_link("Articles", href: articles_path)
    end
  end

  describe "article index" do
    it "lists all articles" do
      visit articles_path
      expect(page).to have_content("Stock Market")
      expect(page).to have_content("Cryptocurrencies")
      expect(page).to have_content("Personal Finance")
    end

    it "has links to individual articles" do
      visit articles_path
      expect(page).to have_link(I18n.t("articles.index.read_more"), href: article_path("investir-en-bourse"))
      expect(page).to have_link(href: article_path("guide-crypto-bitcoin"))
      expect(page).to have_link(href: article_path("communautes-finance-personnelle"))
    end
  end

  describe "article show" do
    it "renders the investir-en-bourse article" do
      visit article_path("investir-en-bourse")
      expect(page).to have_content("Stock Market")
      expect(page).to have_link(I18n.t("articles.show.back"), href: articles_path)
    end

    it "renders the guide-crypto-bitcoin article" do
      visit article_path("guide-crypto-bitcoin")
      expect(page).to have_content("Bitcoin")
      expect(page).to have_link(I18n.t("articles.show.back"), href: articles_path)
    end

    it "renders the communautes-finance-personnelle article" do
      visit article_path("communautes-finance-personnelle")
      expect(page).to have_content("vosfinances")
      expect(page).to have_link(I18n.t("articles.show.back"), href: articles_path)
    end

    context "with a French browser" do
      it "renders the back link in French" do
        page.driver.header("Accept-Language", "fr-FR,fr;q=0.9")
        visit article_path("investir-en-bourse")

        expect(page).to have_link("← Retour aux articles", href: articles_path)
      end
    end
  end
end
