# frozen_string_literal: true

require "rails_helper"

RSpec.describe "TRIX chart controller", type: :system do
  before { driven_by(:selenium_chrome_headless) }

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  before do
    dates = (25.weeks.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) }.last(60)
    dates.each_with_index do |d, i|
      create(:stock_value, asset: stock, date: d,
                           close: 150.0 + (i % 10), open: 149.0, high: 155.0 + (i % 10), low: 145.0 + (i % 10))
    end
    login_as(user, scope: :user)
    visit "/"
    page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
  end

  context "with no TRIX period selected" do
    before { visit instrument_path(symbol: stock.symbol) }

    it "renders the TRIX pane hidden" do
      expect(page).to have_css(".trix-pane[hidden]", visible: :hidden)
    end
  end

  context "with a TRIX period selected" do
    before { visit instrument_path(symbol: stock.symbol, trix_periods: [14]) }

    it "makes the TRIX pane visible after datasets are dispatched" do
      expect(page).to have_css(".trix-pane:not([hidden])", wait: 5)
    end

    it "renders a canvas inside the TRIX pane" do
      expect(page).to have_css(".trix-pane canvas[data-trix-chart-target='canvas']", visible: :all)
    end
  end
end
