# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Instrument URL canonicalization", type: :request do
  let!(:fx_stock) { create(:stock, symbol: "CL=F") }
  let!(:index_stock) { create(:stock, symbol: "^GSPC") }

  context "with = encoded as %3D" do
    it "redirects to the canonical unencoded form" do
      get "/instruments/CL%3DF"
      expect(response).to have_http_status(:moved_permanently)
      expect(response.location).to include("/instruments/CL=F")
    end

    it "preserves query string on redirect" do
      get "/instruments/CL%3DF?start_date=2024-01-01"
      expect(response).to have_http_status(:moved_permanently)
      expect(response.location).to include("/instruments/CL=F")
      expect(response.location).to include("start_date=2024-01-01")
    end

    it "does not redirect the canonical unencoded path" do
      get "/instruments/CL=F"
      expect(response).to have_http_status(:success)
    end
  end

  context "with a French locale prefix" do
    it "redirects to the canonical French path" do
      get "/fr/instruments/CL%3DF/indicators/rsi"
      expect(response).to have_http_status(:moved_permanently)
      expect(response.location).to end_with("/fr/instruments/CL=F/indicators/rsi")
    end

    it "does not redirect the canonical French path" do
      get "/fr/instruments/CL=F"
      expect(response).to have_http_status(:success)
    end
  end

  context "with a symbol Yahoo now quotes under a successor" do
    before { create(:stock, symbol: "BNY") }

    it "redirects to the successor's page" do
      get "/instruments/BK"
      expect(response).to have_http_status(:moved_permanently)
      expect(response.location).to end_with("/instruments/BNY")
    end

    it "keeps the locale, the rest of the path and the query string" do
      get "/fr/instruments/BK/indicators/rsi?start_date=2024-01-01"
      expect(response).to have_http_status(:moved_permanently)
      expect(response.location).to end_with("/fr/instruments/BNY/indicators/rsi?start_date=2024-01-01")
    end
  end

  context "with ^ encoded as %5E" do
    it "does not redirect (canonical form already uses %5E)" do
      get "/instruments/%5EGSPC"
      expect(response).to have_http_status(:success)
    end
  end
end
