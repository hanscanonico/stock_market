# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The signals of an open page", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"
  include_context "with signals of the day"

  before { accept_cookie_consent }
  after { clear_emulated_width }

  it "follow the price, on a 320 px phone in French", :aggregate_failures do
    emulate_width(320)
    price_of("SPY", 101.0)
    visit "/fr/alpha-arena/signals"
    expect(find_by_id("live_signals")).to have_text("aucun n'achèterait")

    price_of("SPY", 120.0)
    page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
    expect(find_by_id("live_signals")).to have_link("Cassure").and have_text("2 achèteraient ou vendraient")
    expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
  end

  it "follow the price on the page of a test" do
    price_of("SPY", 101.0)
    visit "/alpha-arena/examples/breakout/spy"
    expect(page).to have_text("At the newer price of $101.00, it would stay in cash.")

    price_of("SPY", 120.0)
    page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
    expect(page).to have_text("At the newer price of $120.00, it would buy.")
  end
end
