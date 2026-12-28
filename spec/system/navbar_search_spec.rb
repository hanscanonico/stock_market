# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The search box of the header", :js do
  before do
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
    { "NVDA" => "NVIDIA Corporation", "BAC" => "Bank of America Corporation", "BNY" => "Bank of New York Mellon Corporation",
      "MTB" => "M&T Bank Corporation" }.each_with_index do |(symbol, name), i|
      seed_asset_values(create(:stock, symbol: symbol, name: name), [Date.new(2026, 12, 23)]) { { volume: 10_000 - i } }
    end
  end

  def field = find_by_id("navbar-search-field")

  def suggestions = all("[role=option]", minimum: 1).map { |option| option.text.squish }

  def highlighted = find("[role=option][aria-selected=true] .quick-search-symbol").text

  # What the field tells a screen reader about the open list.
  def announced
    { expanded: field["aria-expanded"], option: field["aria-activedescendant"],
      status: find("[data-quick-search-target=status]", visible: :all).text(:all) }
  end

  context "with a mouse" do
    it "leads from a guide to the page of a stock", :aggregate_failures do
      visit articles_path
      field.send_keys("bank")

      expect(page).to have_css("[role=option]", count: 3)
      expect(suggestions.first).to eq("Bank of America Corporation Stock BAC")
      find("[role=option]", text: "M&T Bank").click

      expect(page).to have_current_path("/instruments/MTB")
      expect(field.value).to eq("")
      expect(page).to have_no_css("[role=option]")
    end

    it "is closed and empty on the page that Back returns to", :aggregate_failures do
      visit articles_path
      field.send_keys("bank")
      find("[role=option]", text: "M&T Bank").click
      expect(page).to have_current_path("/instruments/MTB")

      page.go_back
      expect(page).to have_css("h1", text: I18n.t("articles.index.heading"))
      expect(page).to have_no_css("[role=option]")
      expect(announced).to eq(expanded: "false", option: nil, status: "")
    end

    it "is closed on the list that Back returns to from one of its categories", :aggregate_failures do
      visit instruments_path
      field.send_keys("bank")
      expect(page).to have_css("[role=option]", count: 3)
      wait_for_turbo { find_by_id("category-pill-crypto").click }
      expect(page).to have_current_path(instruments_path(category: "crypto"))

      wait_for_turbo { page.go_back }
      expect(page).to have_current_path(instruments_path).and have_link("NVDA")
      expect(page).to have_no_css("[role=option]")
      expect(announced).to eq(expanded: "false", option: nil, status: "")
    end

    it "closes the list on a click elsewhere, and shows it again in the field", :aggregate_failures do
      visit articles_path
      field.send_keys("bank")
      expect(page).to have_css("[role=option]", count: 3)

      find("h2", text: "Investing basics").click
      expect(page).to have_no_css("[role=option]")

      field.click
      expect(page).to have_css("[role=option]", count: 3)
    end
  end

  context "with a keyboard" do
    before { visit articles_path }

    it "moves through the suggestions and opens the one highlighted", :aggregate_failures do
      field.send_keys("bank")
      expect(highlighted).to eq("BAC")
      expect(announced).to match(expanded: "true", option: find("[aria-selected=true]")[:id], status: "3 suggestions")

      field.send_keys(:down)
      expect(highlighted).to eq("BNY")
      field.send_keys(:up, :up)
      expect(highlighted).to eq("MTB")

      field.send_keys(:enter)
      expect(page).to have_current_path("/instruments/MTB")
    end

    it "closes the list with Escape, or once the focus leaves", :aggregate_failures do
      field.send_keys("bank")
      expect(page).to have_css("[role=option]", count: 3)
      field.send_keys(:escape)
      expect(page).to have_no_css("[role=option]")
      expect(announced).to include(expanded: "false", option: nil)

      field.send_keys(:down)
      expect(page).to have_css("[role=option]", count: 3)

      field.send_keys(" qwerty")
      expect(page).to have_text("Nothing matches “bank qwerty”")
      field.send_keys(:tab)
      expect(page).to have_no_text("Nothing matches “bank qwerty”")
    end

    it "takes Escape before the suggestions come" do
      field.send_keys("bank", :escape)
      sleep 0.5 # they are asked for after 0.15 s without typing

      expect(page).to have_no_css("[role=option]")
    end

    it "takes Enter before the suggestions come", :aggregate_failures do
      field.send_keys("nvidia", :enter)
      expect(page).to have_current_path("/instruments/NVDA")

      field.send_keys("bank", :enter)
      expect(page).to have_current_path("/instruments?search=bank")
      expect(page).to have_css("main h1", text: "3 results for “bank”").and have_link("BAC")
      expect(field.value).to eq("bank")
    end

    # The list on screen still answers "ban" while the next letter is on its way.
    it "never opens a suggestion for an earlier text" do
      field.send_keys("ban")
      expect(highlighted).to eq("BAC")
      field.send_keys("k of new", :enter)

      expect(page).to have_current_path("/instruments/BNY")
    end

    it "offers the name meant by a slip" do
      field.send_keys("nvidea")

      expect(page).to have_text("Did you mean").and have_css("[aria-selected=true]", text: "NVIDIA Corporation")
    end
  end

  context "with a phone, in French" do
    before do
      emulate_width(320)
      visit articles_path(locale: :fr)
    end

    after { clear_emulated_width }

    let(:button) { find("button[aria-controls='navbar-search']") }

    it "opens the field from the bar, and stays inside the screen", :aggregate_failures do
      expect(page).to have_no_field("navbar-search-field")
      button.click
      expect(page).to have_field("navbar-search-field", focused: true)

      field.send_keys("bank")
      expect(suggestions.first).to eq("Bank of America Corporation Action BAC")
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to eq(320)

      find("[role=option]", text: "Mellon").click
      expect(page).to have_current_path("/fr/instruments/BNY")
      expect(page).to have_no_field("navbar-search-field")
    end

    it "closes the list, then the field, with Escape", :aggregate_failures do
      button.click
      field.send_keys("bank")
      expect(page).to have_css("[role=option]", count: 3)

      field.send_keys(:escape)
      expect(page).to have_no_css("[role=option]")
      field.send_keys(:escape)
      expect(page).to have_no_field("navbar-search-field")
      expect(page).to have_css("button[aria-controls='navbar-search']:focus")
    end

    it "is open alone, without the menu of links", :aggregate_failures do
      find("button[aria-controls='navbar-links']").click
      expect(page).to have_link("Trouver des actions")

      button.click
      expect(page).to have_no_link("Trouver des actions")
      expect(page).to have_field("navbar-search-field", focused: true)
    end
  end
end
