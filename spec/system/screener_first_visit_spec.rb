# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The screener before a first scan", :js do
  include ActiveSupport::Testing::TimeHelpers

  let(:session_date) { Date.new(2026, 12, 18) }

  before do
    travel_to(Time.utc(2026, 12, 19, 9))
    dates = Array.new(40) { |i| session_date - (39 - i) }
    { "DOWN" => -1.0, "SINK" => -0.5, "FALL" => -0.8, "UP" => 1.0 }.each do |symbol, step|
      seed_asset_values(create(:stock, symbol: symbol, name: "#{symbol.capitalize} Inc."), dates) { |_date, i| { close: 100.0 + (step * i) } }
    end
    seed_average_crossing(create(:stock, symbol: "ROSE", name: "Rosewood International Holdings Inc."), before: 99, last: 104, on: session_date)
    accept_cookie_consent
  end

  after { clear_emulated_width }

  def card = find_by_id("ready_screen")
  def overflow(selector) = page.evaluate_script("(e => e.scrollWidth - e.clientWidth)(document.querySelector('#{selector}'))")

  context "without an account" do
    it "lists the stocks of another choice in place, and still does after Back", :aggregate_failures do
      visit screeners_path
      expect(card).to have_text("3 of the 5 we check, at the close of Dec 18, 2026.").and have_css("tbody tr", text: "DOWN")

      find_link("just rose above their 200-day average").send_keys(:enter)
      expect(card).to have_css("tbody tr", count: 1, text: "ROSE")
      expect(page).to have_css("[role=status]", text: "1 of the 5 we check, at the close of Dec 18, 2026.", visible: :all)
      expect(page.evaluate_script("document.activeElement.id")).to eq("ready_screen_above_average")
      expect(page).to have_current_path(screeners_path)

      card.click_link "ROSE"
      expect(page).to have_current_path(instrument_path("ROSE")).and have_css("h1", text: "Rosewood")
      page.go_back
      expect(card).to have_css("tbody tr", count: 1, text: "ROSE")
      expect(card).to have_css("[aria-current=true]", count: 1, text: "just rose above their 200-day average")
    end

    it "says so for a choice that no stock meets", :aggregate_failures do
      visit screeners_path
      card.click_link "just fell below their 200-day average"

      expect(card).to have_text("None of the 5 we check, at the close of Dec 18, 2026.").and have_no_css("table")
    end

    [320, 390, 800, 960].product(["/screeners", "/fr/screeners"]).each do |width, address|
      it "shows every column on a screen of #{width} px, on #{address}", :aggregate_failures do
        emulate_width(width)
        visit address
        find_by_id("ready_screen_above_average").click

        expect(card).to have_css("tbody tr", count: 1, text: "ROSE")
        expect([overflow("html"), overflow("#ready_screen .assets-table-container")]).to eq([0, 0])
      end
    end
  end

  context "with an account" do
    before { login_as(create(:user), scope: :user) }

    it "fills the form with the condition of a choice", :aggregate_failures do
      visit screeners_path
      card.click_link "kept rising"
      expect(card).to have_css("tbody tr", count: 1, text: "UP")
      card.click_link "Change this search"

      expect(page).to have_css(".screener-results tbody tr", count: 1, text: "UP").and have_no_css("#ready_screen")
      expect(page).to have_select("Condition", selected: "is above").and have_field("Value", with: "70")
    end

    it "puts the matches of a scan in place of the choices", :aggregate_failures do
      visit screeners_path
      expect(card).to have_css("tbody tr", text: "DOWN")

      select "Relative Strength Index (RSI)", from: "Indicator"
      select "is below", from: "Condition"
      fill_in "Value", with: 40
      click_button "Scan"

      expect(page).to have_css(".screener-results tbody tr", text: "DOWN").and have_no_css("#ready_screen")
    end

    it "keeps the form and the choices inside a 320 px screen", :aggregate_failures do
      emulate_width(320)
      visit screeners_path

      expect(card).to have_css("tbody tr", text: "DOWN")
      expect([overflow("html"), overflow("#ready_screen .assets-table-container")]).to eq([0, 0])
    end
  end
end
