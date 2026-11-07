# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Assets", type: :request do
  describe "GET /instruments/:symbol" do
    let(:asset) { create(:stock, symbol: "EA", name: "Electronic Arts Inc.") }

    before { create(:stock_value, asset: asset, date: Date.new(2026, 8, 10), open: 200.0, close: 209.7) }

    it "dates the daily change by its session rather than calling it the past 24 hours" do
      get "/instruments/EA"

      expect(response.body).to include("on Aug 10, 2026")
      expect(response.body).not_to include("past 24 hours")
    end

    it "dates it in French on the French page" do
      get "/fr/instruments/EA"

      expect(response.body).to include("le 10 août 2026")
    end
  end

  describe "GET /instruments" do
    it "counts every search match, not just the first page" do
      30.times { |n| create(:stock, name: "Zeta Holdings #{n}") }

      get instruments_path(search: "Zeta Holdings")

      expect(response.body).to include(
        ERB::Util.html_escape(
          I18n.t("assets.index.search.results", count: 30, query: "Zeta Holdings")
        )
      )
    end
  end
end
