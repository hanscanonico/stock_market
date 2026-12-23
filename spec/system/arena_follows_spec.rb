# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Emails about a tested strategy" do
  let(:user) { create(:user) }

  before do
    driven_by(:rack_test)
    %w[golden_cross breakout].each { |key| create(:arena_backtest, :example, example_key: key, example_symbol: "SPY") }
  end

  it "starts on the strategy's page and stops among the alerts", :aggregate_failures do
    login_as(user, scope: :user)
    visit "/alpha-arena/examples/golden-cross/spy"
    click_button "Email me when it buys or sells"
    expect(page).to have_text("We email you when it buys or sells.")

    visit "/alpha-arena/examples/breakout/spy"
    expect(page).to have_link("Email me when it buys or sells", href: "/pricing")

    visit "/indicator_alerts"
    within("#follows") do
      expect(page).to have_link("Golden cross on the S&P 500 (SPY)", href: "/alpha-arena/examples/golden-cross/spy")
      expect(page).to have_text("in cash, no trade yet")
      click_button "Stop these emails"
    end
    expect(page).to have_text("You can get an email each time a tested strategy buys or sells.")
  end

  it "asks a visitor to sign up, and offers nothing on a test of a whole list", :aggregate_failures do
    create(:arena_backtest, :example)
    visit "/alpha-arena/examples/golden-cross"
    expect(page).to have_no_button("Email me when it buys or sells")

    visit "/alpha-arena/examples/golden-cross/spy"
    click_button "Email me when it buys or sells"
    expect(page).to have_current_path("/users/sign_up")
  end
end
