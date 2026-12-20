# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset row navigation" do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  before do
    driven_by(:selenium_chrome_headless)
    login_as(user, scope: :user)
    accept_cookie_consent
    visit "/instruments"
  end

  context "when clicking the row body" do
    it "navigates to the asset detail page", :js do
      row = find("tr.asset-table-row", text: "AAPL")
      row.find("a.row-link").click
      expect(page).to have_current_path("/instruments/AAPL")
    end
  end

  context "when clicking the watchlist toggle" do
    it "does not navigate away", :js do
      row = find("tr.asset-table-row", text: "AAPL")
      row.find("td.asset-table-watchlist").click
      expect(row).to have_css(".watchlist-toggle.active")
      expect(page).to have_current_path("/instruments")
    end
  end
end
