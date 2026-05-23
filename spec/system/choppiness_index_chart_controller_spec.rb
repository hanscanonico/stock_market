# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Choppiness Index chart controller", type: :system, js: true do
  before { driven_by(:selenium_chrome_headless) }

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  before do
    dates = (25.weeks.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) }.last(60)
    dates.each_with_index do |d, i|
      create(:stock_value, asset: stock, date: d,
                           close: 150.0 + (i % 10), open: 149.0, high: 155.0, low: 145.0,
                           volume: 1_000_000)
    end
    login_as(user, scope: :user)
    visit "/"
    page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
  end

  context "without Choppiness Index enabled" do
    before { visit instrument_path(symbol: stock.symbol) }

    it "renders the Choppiness Index pane hidden" do
      expect(page).to have_css(".choppiness-index-pane[hidden]", visible: :hidden)
    end
  end

  context "with a Choppiness Index period selected" do
    before { visit instrument_path(symbol: stock.symbol, choppiness_index_periods: [14]) }

    it "makes the Choppiness Index pane visible after datasets are dispatched" do
      expect(page).to have_css(".choppiness-index-pane:not([hidden])", wait: 5)
    end

    it "renders a canvas inside the Choppiness Index pane" do
      expect(page).to have_css(
        ".choppiness-index-pane canvas[data-choppiness-index-chart-target='canvas']",
        visible: :all
      )
    end
  end
end
