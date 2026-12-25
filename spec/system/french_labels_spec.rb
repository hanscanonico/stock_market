# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Labels in the language of the page" do
  include ActiveSupport::Testing::TimeHelpers

  before { driven_by(:rack_test) }

  def texts(selector) = all(selector).map { |element| element.text.squish }

  context "with an instrument that has a price" do
    before do
      travel_to(Date.new(2026, 12, 24))
      seed_asset_values(create(:stock, symbol: "AAPL"), [Date.new(2026, 12, 17), Date.new(2026, 12, 18)])
      login_as(create(:user), scope: :user)
    end

    it "names the periods in French", :aggregate_failures do
      visit "/fr/instruments/AAPL"

      expect(texts(".returns-label")).to eq(["1 sem.", "1 mois", "3 mois", "6 mois", "1er janv.", "1 an", "3 ans", "5 ans", "10 ans", "Tout"])

      visit "/fr/investment_simulations"
      expect(texts(".quick-btn")).to eq(["1 mois", "3 mois", "6 mois", "1 an", "2 ans", "5 ans", "10 ans", "20 ans", "30 ans",
                                         "Depuis le 1er janv.", "Tout"])
    end

    it "keeps the short periods in English", :aggregate_failures do
      visit "/instruments/AAPL"

      expect(texts(".returns-label")).to eq(%w[1W 1M 3M 6M YTD 1Y 3Y 5Y 10Y All])

      visit "/investment_simulations"
      expect(texts(".quick-btn")).to eq(%w[1M 3M 6M 1Y 2Y 5Y 10Y 20Y 30Y YTD All])
    end
  end

  context "with a new year that has no session yet" do
    before do
      travel_to(Date.new(2027, 1, 2))
      %w[AMD NVDA].each { |symbol| seed_closes(create(:stock, symbol: symbol), from: Date.new(2025, 12, 1), to: Date.new(2026, 12, 31)) }
    end

    it "names the finished year instead of the year to date", :aggregate_failures do
      visit "/fr/instruments/AMD"
      expect(texts(".returns-label")).to eq(["1 sem.", "1 mois", "3 mois", "6 mois", "2026", "1 an", "3 ans", "5 ans", "10 ans", "Tout"])

      visit "/fr/compare/amd-vs-nvda"
      expect(texts("tbody:last-child th")[2..7]).to eq(["1 semaine", "1 mois", "3 mois", "6 mois", "Depuis le début de 2026", "1 an"])

      visit "/compare/amd-vs-nvda"
      expect(texts("tbody:last-child th")[2..7]).to eq(["1 week", "1 month", "3 months", "6 months", "Since the start of 2026", "1 year"])
    end
  end

  context "with a visitor whose browser is in French" do
    before { page.driver.header("Accept-Language", "fr") }

    it "labels the sign-in and sign-up fields in French", :aggregate_failures do
      visit new_user_session_path
      expect(texts("main label")).to eq(["E-mail", "Mot de passe", "Rester connecté"])

      visit new_user_registration_path
      expect(texts("main .form-group label")).to eq(["E-mail", "Mot de passe", "Confirmation du mot de passe"])
    end
  end

  context "with a list of several pages" do
    before { create_list(:stock, 2) }

    it "tells screen readers the page buttons in French, then in English again", :aggregate_failures do
      visit "/fr/instruments?items=1"
      expect(page).to have_css("a[aria-label='Précédent']").and have_css("a[aria-label='Suivant']")

      visit "/instruments?items=1"
      expect(page).to have_css("a[aria-label='Previous']").and have_css("a[aria-label='Next']")
    end
  end
end
