# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Pivot Points indicator control", type: :system do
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

  context "with Pivot Points disabled" do
    it "renders the indicator control with an unchecked checkbox" do
      visit indicator_instrument_path(symbol: stock.symbol, kind: :pivot_points)

      expect(page).to have_field("pivot_points_enabled", checked: false)
    end
  end

  context "with Pivot Points enabled" do
    it "renders the indicator control with a checked checkbox" do
      visit indicator_instrument_path(symbol: stock.symbol, kind: :pivot_points,
                                      pivot_points_enabled: "1")

      expect(page).to have_field("pivot_points_enabled", checked: true)
    end
  end
end
