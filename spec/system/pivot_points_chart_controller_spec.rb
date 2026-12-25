# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Pivot Points indicator control" do
  before do
    driven_by(:rack_test)
    create(:stock_value, asset: stock, date: 2.days.ago.to_date,
                         close: 150.0, open: 149.0, high: 155.0, low: 145.0)
    create(:stock_value, asset: stock, date: 1.day.ago.to_date,
                         close: 152.0, open: 150.0, high: 157.0, low: 147.0)
    login_as(user, scope: :user)
  end

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  context "with Pivot Points not yet enabled" do
    it "renders the indicator pane without a checkbox" do
      visit indicator_instrument_path(symbol: stock.symbol, kind: :pivot_points)

      expect(page).to have_css("#indicator_pivot_points_settings [data-controller=indicator]")
      expect(page).to have_no_css("input[name='pivot_points_enabled'][type='checkbox']")
    end
  end

  context "with Pivot Points enabled" do
    it "renders the indicator pane" do
      visit indicator_instrument_path(symbol: stock.symbol, kind: :pivot_points,
                                      pivot_points_enabled: "1")

      expect(page).to have_css("#indicator_pivot_points_settings [data-controller=indicator]")
    end
  end
end
