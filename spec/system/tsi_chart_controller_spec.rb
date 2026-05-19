# frozen_string_literal: true

require "rails_helper"

RSpec.describe "TSI chart controller", type: :system do
  before { driven_by(:selenium_chrome_headless) }

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  before do
    dates = (40.weeks.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) }.last(120)
    dates.each_with_index do |d, i|
      create(:stock_value, asset: stock, date: d,
                           close: 150.0 + (i % 10), open: 149.0, high: 155.0 + (i % 10), low: 145.0 + (i % 10))
    end
    login_as(user, scope: :user)
    visit "/"
    page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
  end

  context "with TSI disabled" do
    before { visit instrument_path(symbol: stock.symbol) }

    it "renders the TSI pane hidden" do
      expect(page).to have_css(".tsi-pane[hidden]", visible: :hidden)
    end
  end

  context "with TSI enabled" do
    before { visit instrument_path(symbol: stock.symbol, tsi_enabled: "1") }

    it "makes the TSI pane visible after datasets are dispatched" do
      expect(page).to have_css(".tsi-pane:not([hidden])", wait: 5)
    end

    it "renders a canvas inside the TSI pane" do
      expect(page).to have_css(".tsi-pane canvas[data-tsi-chart-target='canvas']", visible: :all)
    end
  end
end
