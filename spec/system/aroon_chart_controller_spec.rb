# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Aroon chart controller", type: :system do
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

  context "with no Aroon period selected" do
    before { visit instrument_path(symbol: stock.symbol) }

    it "renders the Aroon pane hidden" do
      expect(page).to have_css(".aroon-pane[hidden]", visible: :hidden)
    end
  end

  context "with an Aroon period selected" do
    before { visit instrument_path(symbol: stock.symbol, aroon_periods: [25]) }

    it "makes the Aroon pane visible after datasets are dispatched" do
      expect(page).to have_css(".aroon-pane:not([hidden])", wait: 5)
    end

    it "renders a canvas inside the Aroon pane" do
      expect(page).to have_css(".aroon-pane canvas[data-aroon-chart-target='canvas']", visible: :all)
    end
  end
end
