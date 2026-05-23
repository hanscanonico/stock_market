# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Standard Deviation indicator control", type: :system do
  before { driven_by(:rack_test) }

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }

  before do
    dates = (25.weeks.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) }.last(60)
    dates.each_with_index do |d, i|
      create(:stock_value, asset: stock, date: d,
                           close: 150.0 + (i % 10), open: 149.0, high: 155.0 + (i % 10), low: 145.0 + (i % 10))
    end
    login_as(user, scope: :user)
  end

  context "with no period selected" do
    it "renders the period 20 checkbox unchecked" do
      visit indicator_instrument_path(symbol: stock.symbol, kind: :standard_deviation)

      expect(page).to have_field("standard_deviation_periods[]", with: "20", checked: false)
    end
  end

  context "with period 20 selected" do
    it "renders the period 20 checkbox checked" do
      visit indicator_instrument_path(symbol: stock.symbol, kind: :standard_deviation,
                                      standard_deviation_periods: [20])

      expect(page).to have_field("standard_deviation_periods[]", with: "20", checked: true)
    end
  end
end
