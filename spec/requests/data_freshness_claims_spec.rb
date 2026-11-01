# frozen_string_literal: true

require "rails_helper"

# Prices import once a day (config/recurring.yml), so public copy must not promise anything fresher.
RSpec.describe "Data freshness claims", type: :request do
  let(:overclaim) { /real[- ]?time|temps[- ]r[ée]el|\ben direct\b|\blive (?:prices?|exchange rates?|quotes?|data)\b/i }

  Rails.root.glob("config/locales/*.yml").each do |locale_file|
    it "keeps #{locale_file.basename} free of real-time wording" do
      expect(locale_file.read).not_to match(overclaim)
    end
  end

  describe "rendered pages" do
    before { create(:stock, symbol: "AAPL", name: "Apple") }

    {
      "/" => /Daily Market Data/,
      "/fr" => /données de marché quotidiennes/,
      "/instruments/AAPL" => /end-of-day price/,
      "/fr/instruments/AAPL" => /cours de clôture/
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
