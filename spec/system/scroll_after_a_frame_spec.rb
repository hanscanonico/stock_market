# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Scrolling after a part of the page changed the address", :js do
  before { accept_cookie_consent }

  def scroll_y = page.evaluate_script("Math.round(window.scrollY)")

  def follow_from_the_bottom(link)
    page.scroll_to(link, align: :center)
    left_at = scroll_y
    wait_for_turbo { link.click }
    left_at
  end

  it "opens an instrument at its top after a category, and goes back to its row", :aggregate_failures do
    dates = [2.days.ago.to_date, 1.day.ago.to_date]
    30.times { |i| seed_asset_values(create(:stock, symbol: format("AB%02d", i)), dates) { { close: 100.0 } } }
    visit instruments_path
    wait_for_turbo { find("a[href$='category=stock']", match: :first).click }

    left_at = follow_from_the_bottom(all(".assets-table tbody a").last)
    expect(left_at).to be > 300
    expect(scroll_y).to eq(0)

    wait_for_turbo { page.go_back }
    expect(scroll_y).to be_within(5).of(left_at)
  end

  it "opens the next page at its top after a calculation", :aggregate_failures do
    seed_asset_values(create(:stock, symbol: "AAPL"), (0..60).map { |i| Date.new(2024, 3, 1) + i }) { { close: 100.0 } }
    visit investment_simulations_path(asset_symbol: "AAPL", amount: 100, start_date: "2024-03-01", end_date: "2024-04-15")
    wait_for_turbo { click_button "Calculate" }

    expect(follow_from_the_bottom(find(".footer-nav").find_link(I18n.t("footer.support")))).to be > 300
    expect(scroll_y).to eq(0)
  end
end
