# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset AI descriptions", type: :system do
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

  before do
    driven_by(:rack_test)
    create(:stock_value, asset: stock, date: Date.current, open: 150.0, close: 155.0)
  end

  context "with a description" do
    before do
      create(:asset_description, asset: stock, locale: "en",
                                 body: "Apple designs phones and computers.\n\nIts price follows product cycles.")
      create(:asset_description, asset: stock, locale: "fr",
                                 body: "Apple conçoit des téléphones et des ordinateurs.")
    end

    it "shows the About section with its paragraphs and disclaimer" do
      visit instrument_path(stock.symbol)

      within(".asset-about") do
        expect(page).to have_css("h2", text: "About Apple Inc.")
        expect(page).to have_css("p", text: "Apple designs phones and computers.")
        expect(page).to have_css("p", text: "Its price follows product cycles.")
        expect(page).to have_text(I18n.t("assets.show.about.disclaimer"))
      end
    end

    it "uses the description as the meta description" do
      visit instrument_path(stock.symbol)

      expect(page).to have_css('meta[name="description"][content^="Apple designs phones and computers."]',
                               visible: :all)
    end

    it "shows the French description on the French URL" do
      visit instrument_path(stock.symbol, locale: :fr)

      within(".asset-about") do
        expect(page).to have_css("h2", text: "À propos d'Apple Inc.")
        expect(page).to have_text("Apple conçoit des téléphones et des ordinateurs.")
        expect(page).to have_text(I18n.t("assets.show.about.disclaimer", locale: :fr))
        expect(page).to have_no_text("Apple designs phones")
      end
    end

    context "with a French browser on the English URL" do
      before { page.driver.header("Accept-Language", "fr-FR,fr;q=0.9") }

      it "stays in English and offers the French version" do
        visit instrument_path(stock.symbol)

        expect(page).to have_css(".asset-about h2", text: "About Apple Inc.")
        click_link "Version française"

        expect(page).to have_current_path("/fr/instruments/AAPL")
        expect(page).to have_css(".asset-about h2", text: "À propos d'Apple Inc.")
        click_link "English version"

        expect(page).to have_current_path("/instruments/AAPL")
      end
    end
  end

  context "with markup in the description" do
    before do
      create(:asset_description, asset: stock, locale: "en",
                                 body: %(<script>alert("x")</script><a href="https://evil.example">Click</a>))
    end

    it "renders it as plain text" do
      visit instrument_path(stock.symbol)

      within(".asset-about") do
        expect(page).to have_no_css("script, a", visible: :all)
        expect(page).to have_text(%(<script>alert("x")</script><a href="https://evil.example">Click</a>))
      end
    end
  end

  context "without a description" do
    it "omits the About section" do
      visit instrument_path(stock.symbol)

      expect(page).to have_no_css(".asset-about")
      expect(page).to have_css(
        %(meta[name="description"][content="#{I18n.t('seo.asset.description', name: 'Apple Inc.', symbol: 'AAPL')}"]),
        visible: :all
      )
    end
  end
end
