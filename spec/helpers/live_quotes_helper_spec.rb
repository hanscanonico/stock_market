# frozen_string_literal: true

require "rails_helper"

RSpec.describe LiveQuotesHelper do
  it "writes large amounts with three figures, to line up in a column" do
    amounts = [196_558_036, 1_190_400_000, 1_200_000_000, 40_000_000, 1_000].map { |amount| helper.short_volume(amount) }
    expect(amounts).to eq(%w[197M 1.19B 1.20B 40.0M 1.00K])
  end

  it "counts a few shares one by one" do
    expect([0, 5, 37, 999].map { |shares| helper.short_volume(shares) }).to eq(%w[0 5 37 999])
  end

  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  describe "#listed_close" do
    before { travel_to(Time.utc(2027, 1, 1, 12)) }

    it "leaves the year out of this year's closes and of those of the last six months", :aggregate_failures do
      expect(helper.listed_close(Date.new(2027, 1, 1))).to eq("Close Jan\u00A01")
      expect(helper.listed_close(Date.new(2026, 12, 31))).to eq("Close Dec\u00A031")
      expect(helper.listed_close(Date.new(2026, 7, 2))).to eq("Close Jul\u00A02")
      travel_to(Time.utc(2027, 12, 31, 12))
      expect(helper.listed_close(Date.new(2027, 1, 4))).to eq("Close Jan\u00A04")
    end

    it "gives the year of older ones", :aggregate_failures do
      expect(helper.listed_close(Date.new(2026, 7, 1))).to eq("Close Jul\u00A01,\u00A02026")
      I18n.with_locale(:fr) { expect(helper.listed_close(Date.new(2025, 12, 31))).to eq("Clôture 31\u00A0déc.\u00A02025") }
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

      I18n.with_locale(:fr) { expect(text(live_quote("GC=F", price: 97.0), gold)).to eq("97,00\u00A0$ -3,00\u00A0% Or") }
      expect(text(live_quote("^TNX", price: 5.03, previous_close: 5.01), rate)).to eq("5.03% +0.02 pt US 10 Year Treasury")
    end
  end
end
