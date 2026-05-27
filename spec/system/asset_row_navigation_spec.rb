# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset row navigation", type: :system do
  before { driven_by(:selenium_chrome_headless) }

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  before do
    login_as(user, scope: :user)
    visit "/"
    page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
    visit "/instruments"
  end

  context "when clicking the row body" do
    it "navigates to the asset detail page", js: true do
      row = find("tr.asset-table-row", text: "AAPL")
      row.find("a.row-link").click
      expect(page).to have_current_path("/instruments/AAPL", wait: 5)
    end
  end

  context "when clicking the watchlist toggle" do
    it "does not navigate away", js: true do
      row = find("tr.asset-table-row", text: "AAPL")
      row.find("td.asset-table-watchlist").click
      expect(row).to have_css(".watchlist-toggle.active", wait: 3)
      expect(page).to have_current_path("/instruments")
    end
  end
end
