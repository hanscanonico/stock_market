# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Suggestions for a search that finds nothing" do
  before { create(:stock, symbol: "NVDA", name: "NVIDIA Corporation") }

  context "with JavaScript", :js do
    it "leads from a misspelt name to the page of the asset", :aggregate_failures do
      visit "/fr/instruments?search=nvidea"

      expect(page).to have_text("Vous cherchiez peut-être")
      click_link "NVIDIA Corporation"
      expect(page).to have_current_path("/fr/instruments/NVDA")
      expect(page).to have_css("h1", text: "NVIDIA Corporation")
    end
  end

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "offers the asset a category filter leaves out", :aggregate_failures do
      visit "/instruments?search=nvidia&category=crypto"

      expect(page).to have_css("h1", text: "No results for “nvidia”").and have_css("h2", text: "Did you mean")
      expect(page).to have_link("NVIDIA Corporation", href: "/instruments/NVDA")
    end

    it "says what to try for a word like no other", :aggregate_failures do
      visit "/instruments?search=qwerty"

      expect(page).to have_text("Check the spelling, or try a symbol such as AAPL.")
      expect(page).to have_no_text("Did you mean")
    end
  end
end
