# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Live quotes", :js do
  include_context "with live quotes"

  before do
    create(:stock, symbol: "AAPL", name: "Apple", currency: "USD", current_price: 100, current_price_date: 2.days.ago.to_date)
  end

  after { clear_emulated_width }

  # The browser says so on its own once the page is looked at again.
  def come_back_to_the_page = page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")

  it "replaces the daily close by the live price, then follows it", :aggregate_failures do
    visit instrument_path("AAPL")
    expect(page).to have_css(".asset-price", text: "$100.00")

    publish(live_quote("AAPL", price: 102.5))
    expect(page).to have_css(".asset-price", text: "$102.50").and have_css(".live-quote-status", text: "Live")

    publish(live_quote("AAPL", price: 97.25))
    come_back_to_the_page
    expect(page).to have_css(".asset-price", text: "$97.25").and have_css(".is-negative", text: "▼ -2.75%")
  end

  it "stops asking once the page is left", :aggregate_failures do
    visit instrument_path("AAPL")
    expect(page).to have_css(".asset-price", text: "$100.00")
    click_link "Articles", match: :first
    expect(page).to have_no_css("#live_quote")

    expect(count_of_questions_during((LiveQuotes::InstrumentPrice::WHEN_AWAITED + 0.5).seconds)).to eq(0)
  end

  def count_of_questions_during(duration)
    questions = 0
    count = ->(*, payload) { questions += 1 if payload[:controller] == "LiveQuotesController" }
    ActiveSupport::Notifications.subscribed(count, "start_processing.action_controller") { sleep duration }
    questions
  end

  %w[/instruments/AAPL /fr/instruments/AAPL].each do |path|
    it "fits a 320 px phone at #{path}" do
      publish(live_quote("AAPL", price: 104_321.25))
      emulate_width(320)
      visit path

      expect(page.evaluate_script("document.documentElement.scrollWidth")).to eq(320)
    end
  end
end
