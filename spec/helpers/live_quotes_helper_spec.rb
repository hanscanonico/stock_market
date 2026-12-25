# frozen_string_literal: true

require "rails_helper"

RSpec.describe LiveQuotesHelper do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  describe "#listed_close" do
    it "gives the year of a close only if it isn't this one", :aggregate_failures do
      travel_to(Time.utc(2027, 1, 1, 12))

      expect(helper.listed_close(Date.new(2026, 12, 31))).to eq("Close Dec\u00A031,\u00A02026")
      expect(helper.listed_close(Date.new(2027, 1, 1))).to eq("Close Jan\u00A01")
      I18n.with_locale(:fr) do
        expect(helper.listed_close(Date.new(2026, 12, 31))).to eq("Clôture 31\u00A0déc.\u00A02026")
        expect(helper.listed_close(Date.new(2027, 1, 1))).to eq("Clôture 1er\u00A0janv.")
      end
    end
  end

  describe "#tab_price" do
    def text(quote, asset)
      publish(quote)
      span = helper.tab_price(LiveQuotes::InstrumentPrice.build(asset: asset))
      Nokogiri::HTML5.fragment(span.to_s).at_css("span")&.[]("data-tab-price-text-value")
    end

    it "names a share by its ticker, and says if the price is late", :aggregate_failures do
      share = create(:stock, symbol: "AAPL", name: "Apple", currency: "USD", current_price_date: 2.days.ago.to_date)

      expect(text(live_quote("AAPL", price: 102.5), share)).to eq("$102.50 +2.50% AAPL")
      Rails.cache.clear
      expect(text(live_quote("AAPL", price: 102.5, at: 10.minutes.ago), share)).to eq("$102.50 +2.50% AAPL (delayed)")
    end

    it "names anything else in words, with a rate's change in points", :aggregate_failures do
      gold = create(:commodity, symbol: "GC=F", currency: "USD", current_price_date: 2.days.ago.to_date)
      rate = create(:interest_rate, symbol: "^TNX", name: "US 10 Year Treasury", currency: "USD", current_price_date: 2.days.ago.to_date)

      I18n.with_locale(:fr) { expect(text(live_quote("GC=F", price: 97.0), gold)).to eq("$97.00 -3.00% Or") }
      expect(text(live_quote("^TNX", price: 5.03, previous_close: 5.01), rate)).to eq("5.03% +0.02 pt US 10 Year Treasury")
    end
  end
end
