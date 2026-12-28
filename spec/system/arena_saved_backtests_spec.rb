# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — saved backtests", :js do
  let(:user) { create(:user) }

  let!(:backtest) { create(:arena_backtest, :own_rules, user: user) }

  before do
    create(:arena_backtest, :succeeded, user: user)
    driven_by(:selenium_chrome_headless)
    login_as(user, scope: :user)
    accept_cookie_consent
  end

  it "are named from their result, found at the top of the list, then renamed", :aggregate_failures do
    visit arena_backtests_path
    click_link "Custom rules"
    expect(page).to have_no_field("Name of this backtest")
    find("summary", text: "Save").click
    fill_in "Name of this backtest", with: "RSI under 30"
    click_button "Save"
    expect(page).to have_css("h1", text: "RSI under 30").and have_no_field("Name of this backtest")

    click_link "My backtests"
    within(:xpath, "//h2[.='Saved under a name']/following::table[1]") do
      expect(page).to have_css("tbody tr", count: 1)
      click_link "RSI under 30"
    end

    expect(page).to have_css("h1", text: "RSI under 30").and have_no_css("html[data-turbo-preview]")
    find("summary", text: "Rename").click
    click_button "Remove the name"
    expect(page).to have_css("h1", text: "Custom rules backtest").and have_css("summary", text: "Save")
  end

  it "are compared side by side, then only those left ticked", :aggregate_failures do
    %w[First Second Third].each { |name| create(:arena_backtest, :own_rules, user: user, name: name) }
    visit arena_backtests_path
    click_link "Compare them"
    expect(page).to have_css("tbody tr", count: 3).and have_css(".arena-chart canvas")

    uncheck "Second", exact: false
    click_button "Compare"
    expect(page).to have_css("tbody tr", count: 2).and have_no_css("tbody", text: "Second").and have_unchecked_field("Second", exact: false)

    %w[First Third].each { |name| uncheck name, exact: false }
    click_button "Compare"
    expect(page).to have_text("Tick at least two backtests to compare them.").and have_no_checked_field(visible: :all)
  end

  it "keep a name half typed while a check of their numbers goes on, and take it once sent", :aggregate_failures do
    check = create(:arena_settings_check, backtest: backtest)
    visit arena_backtest_path(backtest)
    expect(page).to have_css("turbo-cable-stream-source[connected]", visible: :all).and have_text("0 of 12 runs done")
    find("summary", text: "Save").click
    fill_in "Name of this backtest", with: "RSI under"

    check.add(nil, nil, 110_000)
    backtest.broadcast_refresh
    expect(page).to have_text("1 of 12 runs done")
    find_field("Name of this backtest", with: "RSI under", focused: true).send_keys(" 30")
    click_button "Save"

    expect(page).to have_css("h1", text: "RSI under 30").and have_no_field("Name of this backtest")
  end
end
