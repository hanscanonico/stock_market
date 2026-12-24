# frozen_string_literal: true

require "rails_helper"

# Everything but the price itself is computed from closes imported once a day, and a current price can be 15 minutes
# late. Only live_quotes.*.yml has fresher words, and shows them with the time of the price (ADR 0026).
RSpec.describe "Data freshness claims" do
  let(:overclaim) { /real[- ]?time|temps[- ]r[ée]el|\ben direct\b|\blive (?:prices?|exchange rates?|quotes?|data)\b/i }

  Rails.root.glob("config/locales/*.yml").reject { it.basename.to_s.start_with?("live_quotes.") }.each do |locale_file|
    it "keeps #{locale_file.basename} free of real-time wording" do
      expect(locale_file.read).not_to match(overclaim)
    end
  end

  describe "rendered pages" do
    before { seed_asset_values(create(:stock, symbol: "AAPL", name: "Apple"), [2.days.ago.to_date, 1.day.ago.to_date]) }

    {
      "/" => /daily closing prices/,
      "/fr" => /cours de clôture quotidiens/,
      "/instruments/AAPL" => /Daily close, .+ · may be delayed/,
      "/fr/instruments/AAPL" => /Clôture du .+ · possiblement différée/,
      "/about" => /computed on our servers from daily closes/
    }.each do |path, honest_wording|
      it "states the data cadence on #{path}" do
        get path

        expect(response).to have_http_status(:ok)
        expect(response.body).to match(honest_wording)
        expect(response.body).not_to match(overclaim)
      end
    end
  end
end
