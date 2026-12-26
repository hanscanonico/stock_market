# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A form left open while the session changed", :forgery_protection, :js do
  let(:member) { create(:user, password: "a long password") }
  let(:follow) { find_button(I18n.t("watchlist.add")) }

  before do
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
    seed_asset_values(create(:stock, symbol: "AAPL"), [Date.new(2024, 3, 1), Date.new(2024, 4, 15)]) { { close: 100.0 } }
  end

  def forget_session = page.driver.browser.manage.delete_cookie(Rails.application.config.session_options[:key])

  it "keeps what was typed, and goes through at the next try", :aggregate_failures do
    visit new_user_session_path
    fill_in "Email", with: member.email
    fill_in "Password", with: "a long password"
    forget_session
    click_button "Sign in"
    expect(page).to have_css(".toast", text: "This page had been open for too long").and have_field("Email", with: member.email)

    click_button "Sign in"
    expect(page).to have_css(".alert-success", text: I18n.t("devise.sessions.signed_in"))
  end

  it "leads a member whose session is over to the page as a guest sees it", :aggregate_failures do
    login_as(member, scope: :user)
    visit instrument_path("AAPL")
    follow
    logout(:user)
    forget_session
    2.times do
      follow.click
      expect(page).to have_css(".toast", text: "You are no longer signed in")
    end

    click_link "Reload the page"
    expect(page).to have_no_css(".toast").and have_link("Sign in").and have_css("h1", text: "AAPL")
  end

  it "doesn't act for the account that signed in since", :aggregate_failures do
    login_as(member, scope: :user)
    visit instrument_path("AAPL")
    follow
    forget_session
    login_as(create(:user), scope: :user)
    2.times do
      follow.click
      expect(page).to have_css(".toast", text: "You signed in after opening this page")
    end

    expect(WatchlistItem.count).to eq(0)
  end
end
