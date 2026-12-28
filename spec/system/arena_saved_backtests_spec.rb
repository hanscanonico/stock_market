# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — saved backtests", :js do
  let(:user) { create(:user) }

  before do
    create(:arena_backtest, :own_rules, user: user)
    create(:arena_backtest, :succeeded, user: user)
    driven_by(:selenium_chrome_headless)
    login_as(user, scope: :user)
    accept_cookie_consent
  end

  it "are named from their result, found at the top of the list, then renamed", :aggregate_failures do
    visit arena_backtests_path
    click_link "Custom rules"
    expect(page).to have_no_field(placeholder: "Name this backtest")
    find("summary", text: "Save").click
    find_field(placeholder: "Name this backtest").fill_in(with: "RSI under 30")
    click_button "Save"
    expect(page).to have_css("h1", text: "RSI under 30").and have_no_field(placeholder: "Name this backtest")

    click_link "My backtests"
    within(find("h2", text: "Saved under a name").find(:xpath, "following-sibling::*[1]")) do
      expect(page).to have_css("tbody tr", count: 1)
      click_link "RSI under 30"
    end

    find("summary", text: "Rename").click
    click_button "Remove the name"
    expect(page).to have_css("h1", text: "Custom rules backtest").and have_css("summary", text: "Save")
  end
end
