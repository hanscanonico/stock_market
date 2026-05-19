# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Ultimate Oscillator chart controller", type: :system do
  before { driven_by(:selenium_chrome_headless) }

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  before do
    dates = (25.weeks.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) }.last(80)
    dates.each_with_index do |d, i|
      create(:stock_value, asset: stock, date: d,
                           close: 150.0 + (i % 10), open: 149.0, high: 155.0 + (i % 10), low: 145.0 + (i % 10))
    end
    login_as(user, scope: :user)
    visit "/"
    page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
  end

  context "with Ultimate Oscillator disabled" do
    before { visit instrument_path(symbol: stock.symbol) }

    it "renders the UO pane hidden" do
      expect(page).to have_css(".ultimate-oscillator-pane[hidden]", visible: :hidden)
    end
  end

  context "with Ultimate Oscillator enabled" do
    before { visit instrument_path(symbol: stock.symbol, ultimate_oscillator_enabled: "1") }

    it "makes the UO pane visible after datasets are dispatched" do
      expect(page).to have_css(".ultimate-oscillator-pane:not([hidden])", wait: 5)
    end

    it "renders a canvas inside the UO pane" do
      expect(page).to have_css(".ultimate-oscillator-pane canvas[data-ultimate-oscillator-chart-target='canvas']", visible: :all)
    end
  end
end
