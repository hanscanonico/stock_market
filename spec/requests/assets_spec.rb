# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Assets", type: :request do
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
