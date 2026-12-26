# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A request over the limit", :js do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  before do
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
    seed_asset_values(stock, [Date.new(2024, 3, 1), Date.new(2024, 4, 15)]) { { close: 100.0 } }
  end

  it "gives a page in place of a simulation, from where one can try again", :aggregate_failures do
    visit investment_simulations_path(asset_symbol: "AAPL", amount: 100, start_date: "2024-03-01", end_date: "2024-04-15")
    expect(page).to have_css(".simulation-outcome")
    refused = true
    refuse_requests { refused }
    fill_in "Amount", with: 300
    click_button "Calculate"

    expect(page).to have_css("h1", text: "Too many requests in a row").and have_text("You can try again in 1 minute.")
    expect(page).to have_current_path(/amount=300/)

    refused = false
    click_link "Try again"
    expect(page).to have_css(".simulation-outcome").and have_field("Amount", with: "300")
  end

  context "with a form of the page" do
    let(:message) { "Too many requests in a row. You can try again in 1 minute." }

    before do
      login_as(create(:user), scope: :user)
      visit instrument_path("AAPL")
    end

    it "says so under the page, until the next try", :aggregate_failures do
      refused = true
      refuse_requests { |request| refused && request.post? }
      find_button(I18n.t("watchlist.add")).click
      expect(page).to have_css(".toast", text: message).and have_button(I18n.t("watchlist.add"), disabled: false)
      expect(page.evaluate_script("getComputedStyle(document.querySelector('.toast')).animationName")).to eq("none")

      refused = false
      find_button(I18n.t("watchlist.add")).click
      expect(page).to have_button(I18n.t("watchlist.remove")).and have_no_css(".toast")
    end

    it "closes the list of indicators, which would hide the message", :aggregate_failures do
      refuse_requests(&:post?)
      click_button I18n.t("indicator_picker.add_indicator")
      find("dialog [data-kind=rsi]").click

      expect(page).to have_css(".toast", text: message).and have_css("h1", text: "Apple Inc.").and have_no_css("dialog")
      find(".toast-dismiss").click
      expect(page).to have_no_css(".toast")
    end

    it "doesn't say it again to someone who comes back to the page", :aggregate_failures do
      refuse_requests(&:post?)
      find_button(I18n.t("watchlist.add")).click
      expect(page).to have_css(".toast", text: message)
      within("#navbar-links") { click_link "Articles" }
      expect(page).to have_css("h1", text: "Investing guides")
      page.go_back

      expect(page).to have_css("h1", text: "Apple Inc.").and have_no_css(".toast")
    end
  end

  it "leaves the preview of an alert as it was", :aggregate_failures do
    login_as(create(:user), scope: :user)
    visit new_indicator_alert_path(asset_id: stock.id)
    expect(page).to have_css("#alert_preview", text: "Apple Inc.")
    refuse_requests { |request| request.path == preview_indicator_alerts_path }
    select I18n.t("assets.show.sma.title"), from: "indicator_alert[indicator_kind]"

    expect(page).to have_css("#alert_preview[src*='sma'][complete]")
    expect(page).to have_css("#alert_preview", text: "Apple Inc.").and have_no_css(".turbo-frame-error")
  end
end
