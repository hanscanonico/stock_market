# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Launch offer bar", :js do
  before do
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
  end

  def close_button = find("button[aria-label='Close the launch offer']")
  def close_the_bar = close_button.click

  it "leads to the plans, where it no longer shows", :aggregate_failures do
    visit support_path
    find(".offer-bar").click_link("See the plans")

    expect(page).to have_css("h1", text: "Choose your plan")
    expect(page).to have_no_css(".offer-bar")
  end

  it "closes at once, and stays closed on the next pages", :aggregate_failures do
    visit support_path
    close_the_bar
    expect(page).to have_no_css(".offer-bar")

    click_link "About"
    expect(page).to have_css("h1", text: "About VantageLedger")
    expect(page).to have_no_css(".offer-bar", visible: :all)
  end

  it "remembers for 30 days" do
    visit support_path
    close_the_bar
    cookie = page.driver.browser.manage.cookie_named(LaunchOfferHelper::CLOSED_COOKIE.to_s)

    expect(cookie[:expires].to_time).to be_within(1.hour).of(30.days.from_now)
  end

  it "stays closed on the way back to a page left with it open", :aggregate_failures do
    visit support_path
    click_link "About"
    expect(page).to have_css("h1", text: "About VantageLedger")
    close_the_bar
    page.go_back

    expect(page).to have_no_css("h1", text: "About VantageLedger")
    expect(page).to have_no_css(".offer-bar")
  end

  it "closes from the keyboard" do
    visit support_path
    close_button.send_keys(:enter)

    expect(page).to have_no_css(".offer-bar")
  end

  context "with a phone" do
    after { clear_emulated_width }

    def bottom_of(selector) = find(selector).evaluate_script("this.getBoundingClientRect().bottom")
    def top_of(selector) = find(selector).evaluate_script("this.getBoundingClientRect().top")

    it "fits above the header and leaves the cookie notice alone, in both languages", :aggregate_failures do
      page.execute_script("localStorage.removeItem('cookie_consent')")

      ["/support", "/fr/support"].product([390, 320]).each do |path, width|
        emulate_width(width)
        visit path

        expect(page_overflow).to eq(0), "#{path} at #{width}"
        expect(bottom_of(".offer-bar")).to be <= top_of(".navbar-bar")
        expect(bottom_of(".offer-bar")).to be <= top_of(".cookie-banner")
        expect(find(".offer-bar-close").rect).to have_attributes(width: be >= 24, height: be >= 24)
      end
    end
  end
end
