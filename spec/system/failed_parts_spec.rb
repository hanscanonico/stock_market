# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A part of the page that can't be loaded", :js do
  let(:apple) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:message) { "Part of the page could not be loaded. Try again in a moment." }

  before do
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
    [apple, create(:stock, symbol: "MSFT", name: "Microsoft Corporation", currency: "USD")].each do |stock|
      seed_asset_values(stock, [Date.new(2024, 3, 1), Date.new(2024, 4, 15)]) { { close: 100.0 } }
    end
  end

  def refuse_parts = refuse_requests { |request| request.has_header?("HTTP_TURBO_FRAME") }

  def chosen_periods = all(".indicator-chip:has(:checked)").map(&:text)

  def open_assets = find("#price_alert_asset_id + .ts-wrapper .ts-control").click

  def choose_microsoft = find(".ts-dropdown .option", text: "MSFT").click

  it "goes back to what it was, and says so in the page's language", :aggregate_failures do
    visit instrument_path("AAPL", locale: :fr, sma_periods: [20])
    expect(page).to have_css(".indicator-chip:has(:checked)", text: "20")
    refuse_parts
    find(".indicator-chip", text: "50").click

    expect(page).to have_css(".toast", text: "Une partie de la page n'a pas pu se charger. Réessayez dans un instant.")
    expect(chosen_periods).to eq(%w[20])
    expect(page).to have_no_text("Content missing")
  end

  # The server's answers wait for a word of the example.
  def hold_the_periods(refused:)
    Queue.new.tap do |answers|
      refuse_requests { |request| request.get_header("HTTP_TURBO_FRAME") == "indicator_sma_settings" && answers.pop && refused }
    end
  end

  it "keeps every choice made before the answer", :aggregate_failures do
    visit instrument_path("AAPL", sma_periods: [20])
    expect(page).to have_css(".indicator-chip:has(:checked)", text: "20")
    answers = hold_the_periods(refused: false)
    %w[50 100].each { |period| find(".indicator-chip", exact_text: period).click }
    expect(page).to have_css("#indicator_sma_settings[busy]")
    expect(chosen_periods).to eq(%w[20 50 100])

    2.times { answers.push(:now) }
    expect(page).to have_css("#indicator_sma_settings:not([busy])")
    expect(chosen_periods).to eq(%w[20 50 100])
  end

  it "says nothing on the page opened in the meantime", :aggregate_failures do
    visit instrument_path("AAPL", sma_periods: [20])
    expect(page).to have_css(".indicator-chip:has(:checked)", text: "20")
    answers = hold_the_periods(refused: true)
    find(".indicator-chip", text: "50").click
    within("#navbar-links") { click_link "Articles" }
    expect(page).to have_css("h1", text: "Investing guides")

    page.execute_script("addEventListener('turbo:frame-missing', () => document.body.classList.add('late-answer'))")
    answers.push(:now)
    expect(page).to have_css("body.late-answer").and have_no_css(".toast")
  end

  it "doesn't offer the levels of the asset chosen before", :aggregate_failures do
    login_as(create(:user), scope: :user)
    visit new_price_alert_path(asset_id: apple.id)
    expect(page).to have_link("+5% $105.00")
    refuse_parts
    open_assets
    choose_microsoft

    expect(page).to have_css(".toast", text: message).and have_css(".ts-control", text: "MSFT")
    expect(page).to have_no_css(".alert-level")
  end

  it "takes away the preview of another condition, says so once, and shows it again at the next change", :aggregate_failures do
    login_as(create(:user), scope: :user)
    visit new_indicator_alert_path(asset_id: apple.id)
    expect(page).to have_css("#alert_preview", text: "Apple Inc.")
    refused = true
    refuse_requests { |request| refused && request.path == preview_indicator_alerts_path }
    fill_in "Value", with: 31
    expect(page).to have_css(".toast", text: message).and have_no_css("#alert_preview", text: "Apple Inc.")

    page.execute_script("document.querySelector('.toast').classList.add('already-read')")
    fill_in "Value", with: 32
    expect(page).to have_css("#alert_preview[src*='=32'][complete]").and have_css(".toast.already-read")

    refused = false
    fill_in "Value", with: 32
    expect(page).to have_css("#alert_preview", text: "Apple Inc.").and have_no_css(".toast")
  end

  it "closes the suggestions for an earlier search, without a word", :aggregate_failures do
    visit articles_path
    find_by_id("navbar-search-field").send_keys("app")
    expect(page).to have_css("[role=option]", text: "Apple Inc.")
    refuse_parts
    find_by_id("navbar-search-field").send_keys("x")

    expect(page).to have_no_css("[role=option]").and have_css("#navbar-search-field[aria-expanded=false]")
    expect(page).to have_no_css(".toast")
  end

  context "without a connection" do
    let(:message) { "You are offline. Try again once the connection is back." }

    after { page.driver.browser.delete_network_conditions }

    def lose_the_connection = page.driver.browser.network_conditions = { offline: true, latency: 0, throughput: 0 }

    it "says so until the connection is back", :aggregate_failures do
      visit instrument_path("AAPL", sma_periods: [20])
      expect(page).to have_css(".indicator-chip:has(:checked)", text: "20")
      lose_the_connection
      find(".indicator-chip", text: "50").click
      expect(page).to have_css(".toast", text: message)
      expect(chosen_periods).to eq(%w[20])

      page.driver.browser.delete_network_conditions
      expect(page).to have_no_css(".toast")
    end

    it "doesn't offer the levels of the asset chosen before", :aggregate_failures do
      login_as(create(:user), scope: :user)
      visit new_price_alert_path(asset_id: apple.id)
      expect(page).to have_link("+5% $105.00")
      open_assets
      expect(page).to have_css(".ts-dropdown .option", text: "MSFT")
      lose_the_connection
      choose_microsoft

      expect(page).to have_css(".toast", text: message).and have_no_css(".alert-level")
    end
  end
end
