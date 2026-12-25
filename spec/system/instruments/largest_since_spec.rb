# frozen_string_literal: true

require "rails_helper"

RSpec.describe "How unusual the move of the day is", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    dates = (Date.new(2025, 1, 2)..Date.new(2026, 12, 22)).select(&:on_weekday?)
    apple = create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD")
    seed_asset_values(apple, dates) { |date, _i| { close: date == Date.new(2025, 4, 4) ? 95.0 : 100.0 } }
    apple.refresh_price_cache!
    publish(live_quote("AAPL", price: 99.5))
  end

  after { clear_emulated_width }

  { "/instruments/AAPL" => "it would be its largest one-day fall since Apr 4, 2025 (-5.00%)",
    "/fr/instruments/AAPL" => "ce serait sa plus forte baisse en un jour depuis le 4 avril 2025 (-5,00 %)" }.each do |path, sentence|
    it "comes and goes with the price at #{path}, on a 320 px phone", :aggregate_failures do
      emulate_width(320)
      visit path
      expect(page).to have_css("#live_quote", text: /-0[.,]50/).and have_no_text(sentence)

      publish(live_quote("AAPL", price: 97.0))
      page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
      expect(page).to have_css("#live_quote p", text: sentence)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to eq(320)

      publish(live_quote("AAPL", price: 99.8))
      page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
      expect(page).to have_css("#live_quote", text: /-0[.,]20/).and have_no_text(sentence)
    end
  end
end
