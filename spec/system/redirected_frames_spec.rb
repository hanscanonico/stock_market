# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A part of the page whose request is sent elsewhere", :js do
  include ActiveSupport::Testing::TimeHelpers

  before do
    driven_by(:selenium_chrome_headless)
    seed_asset_values(create(:stock, symbol: "AAPL"), [Date.new(2024, 3, 1), Date.new(2024, 4, 15)]) { { close: 100.0 } }
  end

  # Reading the browser's log also empties it.
  def frame_errors = page.driver.browser.logs.get(:browser).map(&:message).grep(/did not contain the expected/)

  # The chart's request would otherwise meet the ended session before the star does. A style also hides the
  # status for a moment while it loads.
  def wait_for_chart = expect(page).to have_css(".chart-status[hidden]", visible: :hidden)

  it "opens the sign-in page for a member whose session no longer signs them in, and Back returns to the instrument", :aggregate_failures do
    login_as(create(:user), scope: :user)
    visit support_path
    visit instrument_path("AAPL")
    expect(page).to have_css(".watchlist-toggle")
    page.execute_script("window.sameDocument = true")
    wait_for_chart
    forget_session
    frame_errors
    find(".watchlist-toggle").click

    expect(page).to have_current_path(new_user_session_path)
    expect(page).to have_css(".alert-error", text: I18n.t("devise.failure.unauthenticated"))
    expect(page.evaluate_script("window.sameDocument")).to be(true)
    expect(frame_errors).to be_empty

    page.go_back
    expect(page).to have_current_path(instrument_path("AAPL"))
  end

  context "with a member back after hours away" do
    let(:watchlist_link) { find(".navbar-dropdown-menu a[href='#{watchlist_path}']") }

    before do
      login_as(create(:user), scope: :user)
      visit instrument_path("AAPL")
      wait_for_chart
      travel 3.hours
    end

    def hover_over_the_watchlist
      find(".navbar-dropdown-trigger").click
      watchlist_link.hover
      eventually(be_positive) do
        page.evaluate_script("performance.getEntriesByName(arguments[0]).length", watchlist_link[:href])
      end
    end

    it "says that the session has expired, also after the page asked for prices and a link was hovered", :aggregate_failures do
      page.evaluate_async_script("fetch(arguments[0]).then(() => arguments[1]())", live_header_path)
      hover_over_the_watchlist
      find(".watchlist-toggle").click

      expect(page).to have_css(".alert-error", text: I18n.t("devise.failure.timeout"))
      expect(page).to have_current_path(instrument_path("AAPL"))
    end

    it "says so on the page of a hovered link too, once it is clicked", :aggregate_failures do
      hover_over_the_watchlist
      watchlist_link.click

      expect(page).to have_current_path(new_user_session_path)
      expect(page).to have_css(".alert-error", text: I18n.t("devise.failure.timeout"))
    end
  end

  it "opens the sign-in page for a visitor whose day's simulations ran out while the page was open", :aggregate_failures do
    visit investment_simulations_path(asset_symbol: "AAPL", amount: 100, start_date: "2024-03-01", end_date: "2024-04-15")
    expect(page).to have_css(".simulation-outcome")
    stub_const("Entitlement::GUEST_DAILY_SIMULATIONS", 0)
    fill_in "amount", with: 200
    click_button "Calculate"

    expect(page).to have_current_path(new_user_session_path)
    expect(page).to have_css(".alert-error", text: I18n.t("flash.admin.simulation_limit", limit: 0))
  end

  it "stays on the page after an error, and says what happened", :aggregate_failures do
    login_as(create(:user), scope: :user)
    visit instrument_path("AAPL")
    expect(page).to have_css(".watchlist-toggle")
    Asset.find_by(symbol: "AAPL").destroy!
    find(".watchlist-toggle").click

    expect(page).to have_css(".toast", text: "This no longer exists.").and have_css(".watchlist-toggle")
    expect(page).to have_current_path(instrument_path("AAPL"))
  end
end
