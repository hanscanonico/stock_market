# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The keyboard's focus and the bar at the top of the page", :js do
  include ActiveSupport::Testing::TimeHelpers

  # The page lists the dates to come: a year of them makes a table taller than the window.
  before do
    travel_to(Time.utc(2026, 12, 25, 12))
    accept_cookie_consent
    visit "/market-dates"
  end

  def scroll_to(position) = page.execute_script("window.scrollTo({ top: #{position}, behavior: 'instant' })")

  # Pages scroll smoothly: read once this one has kept still for a tenth of a second.
  def at_rest(script)
    page.evaluate_async_script(<<~JS)
      const done = arguments[0]
      let last = -1, still = 0
      const timer = setInterval(() => {
        still = window.scrollY === last ? still + 1 : 0
        last = window.scrollY
        if (still < 5) return
        clearInterval(timer)
        done(#{script})
      }, 20)
    JS
  end

  def space_under_the_bar(element)
    at_rest("#{element}.getBoundingClientRect().top - document.querySelector('.navbar-bar').getBoundingClientRect().bottom")
  end

  # Goes back with Shift+Tab from a link to the one before it, which the bar covers.
  def go_back_to_a_covered_link(selector)
    covered, focused = all(selector).values_at(2, 3)
    scroll_to(covered.evaluate_script("this.getBoundingClientRect().top + window.scrollY") - 10)
    focused.execute_script("this.focus({ preventScroll: true })")
    page.driver.browser.action.key_down(:shift).send_keys(:tab).key_up(:shift).perform
    expect(covered).to match_css(":focus")
  end

  it "brings a link out from behind the bar" do
    go_back_to_a_covered_link(".period-table a")

    expect(space_under_the_bar("document.activeElement")).to be_between(0, 20)
  end

  it "brings the row of links that scrolls away out from behind the bar" do
    go_back_to_a_covered_link(".navbar-links a")

    expect(space_under_the_bar("document.activeElement")).to be_between(0, 20)
  end

  it "leaves the headings of a table taller than the window in sight", :aggregate_failures do
    table = find(".period-table-container")
    expect(table.evaluate_script("this.offsetHeight > window.innerHeight")).to be(true)

    find_link("Download the file").execute_script("this.focus()")
    page.driver.browser.action.send_keys(:tab).perform

    expect(table).to match_css(":focus")
    expect(space_under_the_bar("document.activeElement.querySelector('th')")).to be_between(0, 20)
  end

  it "doesn't move the page for a button replaced after a click", :aggregate_failures do
    login_as(create(:user), scope: :user)
    visit instrument_path(symbol: create(:stock_value).asset.symbol)
    star = find(".watchlist-toggle")
    scroll_to(star.evaluate_script("this.getBoundingClientRect().top - document.querySelector('.navbar-bar').getBoundingClientRect().bottom") - 8)
    before = at_rest("window.scrollY")
    star.click

    expect(page).to have_css(".watchlist-toggle.active:focus")
    expect(at_rest("window.scrollY")).to eq(before)
  end

  it "doesn't move the page for the search in the bar" do
    scroll_to(600)
    find_by_id("navbar-search-field").send_keys("mic")

    expect(at_rest("window.scrollY")).to eq(600)
  end
end
