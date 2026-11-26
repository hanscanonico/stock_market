# frozen_string_literal: true

require "rails_helper"

RSpec.describe "About page", type: :system do
  before { driven_by(:rack_test) }

  it "is reachable from the footer" do
    visit root_path

    within(".site-footer") { click_link "About" }

    expect(page).to have_current_path(about_path)
    expect(page).to have_css("h1", text: "About VantageLedger")
  end

  it "says who runs the site" do
    visit about_path

    expect(page).to have_text("built and run by one independent developer")
  end

  it "gives a corrections channel on the site's own domain" do
    visit about_path

    within(".about-corrections") do
      expect(page).to have_link("support@vantage-ledger.com", href: "mailto:support@vantage-ledger.com")
    end
  end

  it "states that no individual stock is promoted" do
    visit about_path

    expect(page).to have_text("We don't promote individual stocks")
  end

  context "with a French browser" do
    before { page.driver.header("Accept-Language", "fr-FR,fr;q=0.9") }

    it "serves the page in French" do
      visit about_path

      expect(page).to have_css("h1", text: "À propos de VantageLedger")
    end
  end

  describe "contact address" do
    %w[/about /support /privacy].each do |path|
      it "uses the real-domain address on #{path}" do
        visit path

        expect(page).to have_link("support@vantage-ledger.com")
        expect(page.html).not_to include("gmail.com")
      end
    end
  end
end
