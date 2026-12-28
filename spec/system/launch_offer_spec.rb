# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Launch offer bar", :js do
  before do
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
  end

  def close_the_bar = find("button[aria-label='Close the launch offer']").send_keys(:enter)

  # The bar waits for a visitor's second page.
  def go_on_to_support(from: about_path)
    visit from
    click_link "Support"
    expect(page).to have_css("h1", text: "Support").and have_css(".offer-bar")
  end

  it "lets a visitor read a first page before it shows", :aggregate_failures do
    visit about_path
    expect(page).to have_no_css(".offer-bar", visible: :all)

    click_link "Support"
    expect(page).to have_css(".offer-bar", text: "Launch price")
  end

  it "leads to the plans, where it no longer shows", :aggregate_failures do
    go_on_to_support
    find(".offer-bar").click_link("See the plans")

    expect(page).to have_css("h1", text: "Never miss a move on the stocks you follow")
    expect(page).to have_no_css(".offer-bar")
  end

  it "closes at once, and stays closed on the next pages for 30 days", :aggregate_failures do
    go_on_to_support
    close_the_bar
    expect(page).to have_no_css(".offer-bar")
    cookie = page.driver.browser.manage.cookie_named(ClosedLaunchOffer::COOKIE.to_s)
    browser_time = Time.zone.at(page.evaluate_script("Date.now()") / 1000)
    expect(cookie[:expires].to_time).to be_within(1.hour).of(browser_time + 30.days)

    click_link "About"
    expect(page).to have_css("h1", text: "About VantageLedger")
    expect(page).to have_no_css(".offer-bar", visible: :all)
  end

  it "stays closed on the way back to a page left with it open", :aggregate_failures do
    go_on_to_support
    click_link "About"
    expect(page).to have_css("h1", text: "About VantageLedger")
    close_the_bar
    page.go_back

    expect(page).to have_css("h1", text: "Support")
    expect(page).to have_no_css(".offer-bar")
  end

  it "leaves the keyboard at the header that follows it" do
    go_on_to_support
    close_the_bar
    page.driver.browser.action.send_keys(:tab).perform

    expect(page).to have_css(".navbar-logo:focus")
  end

  context "with a phone on its side" do
    after { clear_emulated_width }

    it "leaves the end of the header's menu on the screen" do
      page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 640, height: 320, deviceScaleFactor: 1, mobile: true)
      go_on_to_support
      find("button[aria-controls='navbar-links']").click

      expect(find_by_id("navbar-links").rect.then { it.y + it.height }).to be <= 320
    end
  end

  context "with a phone" do
    after { clear_emulated_width }

    def top_of(selector) = find(selector).rect.y
    def bottom_of(selector) = find(selector).rect.then { it.y + it.height }

    it "fits above the header and leaves the cookie notice alone, in both languages", :aggregate_failures do
      page.execute_script("localStorage.removeItem('cookie_consent')")

      ["/about", "/fr/about"].product([390, 320]).each do |path, width|
        emulate_width(width)
        go_on_to_support(from: path)

        expect(page_overflow).to eq(0), "after #{path} at #{width}"
        expect(bottom_of(".offer-bar")).to be <= top_of(".navbar-bar")
        expect(bottom_of(".offer-bar")).to be <= top_of(".cookie-banner")
        expect(find(".offer-bar-close").rect).to have_attributes(width: be >= 24, height: be >= 24)
      end
    end

    it "leaves the header's menus as much room under the notice of a refused payment", :aggregate_failures do
      login_as(create(:user, :with_stripe, subscription_status: "past_due"), scope: :user)
      emulate_width(320)

      ["/support", "/fr/support"].each do |path|
        visit path
        expect(page_overflow).to eq(0)
        expect(find(".offer-bar-warning").rect.height).to be <= 56
      end
    end

    it "leaves the header's menu under the header, before and after the bar has scrolled away", :aggregate_failures do
      emulate_width(390)
      go_on_to_support

      [0, 300].each do |scrolled|
        page.execute_script("window.scrollTo({ top: #{scrolled}, behavior: 'instant' })")
        find("button[aria-controls='navbar-links']").click
        expect(top_of("#navbar-links")).to be_within(1).of(bottom_of(".navbar-bar"))
        find("button[aria-controls='navbar-links']").send_keys(:escape)
        expect(page).to have_no_css("#navbar-links")
      end
    end
  end
end
