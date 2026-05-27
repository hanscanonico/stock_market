# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Heikin-Ashi indicator control", type: :system do
  before { driven_by(:rack_test) }

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  before do
    create(:stock_value, asset: stock, date: 2.days.ago.to_date,
                         close: 150.0, open: 149.0, high: 155.0, low: 145.0)
    create(:stock_value, asset: stock, date: 1.day.ago.to_date,
                         close: 152.0, open: 150.0, high: 157.0, low: 147.0)
    login_as(user, scope: :user)
  end

  context "with Heikin-Ashi not yet enabled" do
    it "renders the indicator pane without a checkbox" do
      visit indicator_instrument_path(symbol: stock.symbol, kind: :heikin_ashi)

      expect(page).to have_selector(".heikin_ashi-controls")
      expect(page).not_to have_selector("input[name='heikin_ashi_enabled'][type='checkbox']")
    end
  end

  context "with Heikin-Ashi enabled" do
    it "renders the indicator pane" do
      visit indicator_instrument_path(symbol: stock.symbol, kind: :heikin_ashi,
                                      heikin_ashi_enabled: "1")

      expect(page).to have_selector(".heikin_ashi-controls")
    end
  end
end
