# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Labels in the language of the page" do
  before { driven_by(:rack_test) }

  def texts(selector) = all(selector).map { |element| element.text.squish }

  context "with an instrument that has a price" do
    before { seed_asset_values(create(:stock, symbol: "AAPL"), [Date.new(2026, 12, 17), Date.new(2026, 12, 18)]) }

    it "names the periods in French", :aggregate_failures do
      visit "/fr/instruments/AAPL"

      expect(texts(".returns-label")).to eq(["1 sem.", "1 mois", "3 mois", "Depuis janv.", "1 an", "3 ans", "5 ans"])
      expect(texts(".quick-btn")).to eq(["1 mois", "3 mois", "6 mois", "1 an", "2 ans", "5 ans", "10 ans", "20 ans", "30 ans",
                                         "Depuis le 1er janv.", "Tout"])
    end

    it "keeps the short periods in English", :aggregate_failures do
      visit "/instruments/AAPL"

      expect(texts(".returns-label")).to eq(%w[1W 1M 3M YTD 1Y 3Y 5Y])
      expect(texts(".quick-btn")).to eq(%w[1M 3M 6M 1Y 2Y 5Y 10Y 20Y 30Y YTD All])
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
