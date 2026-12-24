# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Screener on a phone", :js do
  include ActiveSupport::Testing::TimeHelpers

  before do
    travel_to(Time.utc(2026, 12, 19, 9))
    dates = Array.new(30) { |i| Date.new(2026, 12, 18) - (29 - i) }
    seed_asset_values(create(:stock, symbol: "AAPL", name: "Apple Inc."), dates) { |_date, i| { close: 100.0 - i } }
    login_as(create(:user), scope: :user)
    accept_cookie_consent
  end

  # Selenium reuses one browser across examples, so the viewport must not leak.
  after { clear_emulated_width }

  def right_edge(selector) = page.evaluate_script("document.querySelector('#{selector}').getBoundingClientRect().right")

  it "keeps the form and the matches inside a 320 px screen", :aggregate_failures do
    emulate_width(320)
    visit screeners_path(indicator_kind: "rsi", period: 14, output: "value", comparator: "is_below", threshold: 30)

    expect(page).to have_css(".screener-results", text: "AAPL")
    expect(right_edge(".screener-form-panel")).to be <= 320
    expect(right_edge(".screener-results")).to be <= 320
    expect(right_edge(".screener-results tbody td:last-child")).to be <= 320
  end
end
