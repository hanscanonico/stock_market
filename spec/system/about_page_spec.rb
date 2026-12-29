# frozen_string_literal: true

require "rails_helper"

RSpec.describe "About page" do
  before { driven_by(:rack_test) }

  it "is reachable from the footer" do
    visit root_path

    within(".site-footer") { click_link "About" }

    expect(page).to have_current_path(about_path)
    expect(page).to have_css("h1", text: "About VantageLedger")
  end

  it "says what the site is for, and leads to its tools, its results and what it sells", :aggregate_failures do
    visit about_path

    within(".article-content") do
      expect(first("p")).to have_text("what an investing idea would have made on past prices")
      { "Test your own rules" => new_arena_backtest_path, "Find the stocks" => screeners_path, "Get an email" => stock_alerts_path,
        "Every test of a well-known strategy" => arena_examples_path, "Pro" => new_subscription_path }
        .each { |name, address| expect(page).to have_link(name, href: address) }
    end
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
      expect(page).to have_link("Trouvez les actions").and have_no_text("screener")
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
