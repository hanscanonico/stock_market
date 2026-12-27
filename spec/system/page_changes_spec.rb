# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Going from place to place", :js do
  include UnderTheNavbar

  before { visit market_statistics_path }

  def scroll_y = page.evaluate_script("Math.round(window.scrollY)")

  it "opens a page at its top, and goes back to the place that was left, without sliding there", :aggregate_failures do
    link = find("main").find_link("Days of 1%, 2% or more")
    page.scroll_to(link, align: :center)
    left_at = scroll_y
    expect(left_at).to be > 1000

    wait_for_turbo { link.click }
    expect(scroll_y).to eq(0)

    wait_for_turbo { page.go_back }
    expect(scroll_y).to be_within(5).of(left_at)
  end

  it "opens a page at its top from a place that a link of the page before has reached", :aggregate_failures do
    find("main").click_link("Falls")
    expect(space_under_the_bar("document.querySelector('#falls')")).to be_between(0, 100)

    wait_for_turbo { find_by_id("falls").click_link("Bear markets") }
    expect(scroll_y).to eq(0)
  end

  it "opens a page at a place at once", :aggregate_failures do
    visit "/up"
    visit market_statistics_path(anchor: "falls")

    expect(scroll_y).to be > 1000
    expect(space_under_the_bar("document.querySelector('#falls')")).to be_between(0, 100)
  end

  describe "a link to a place in the same page" do
    def places = places_on_the_way("document.querySelector(\"a[href='#falls']\").click()")

    it "slides to it", :aggregate_failures do
      expect(places.size).to be > 2
      expect(space_under_the_bar("document.querySelector('#falls')")).to be_between(0, 100)
    end

    context "with less motion asked for" do
      include_context "with less motion asked for"

      it "jumps to it", :aggregate_failures do
        expect(places.size).to be <= 2
        expect(space_under_the_bar("document.querySelector('#falls')")).to be_between(0, 100)
      end
    end
  end
end
