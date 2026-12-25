# frozen_string_literal: true

require "rails_helper"

RSpec.describe "MACD indicator gating" do
  before do
    driven_by(:rack_test)
    create(:stock_value, asset: stock, date: 3.days.ago.to_date, close: 150.0, open: 149.0, high: 151.0, low: 148.0)
    create(:stock_value, asset: stock, date: 2.days.ago.to_date, close: 155.0, open: 154.0, high: 156.0, low: 153.0)
    create(:stock_value, asset: stock, date: 1.day.ago.to_date, close: 160.0, open: 159.0, high: 161.0, low: 158.0)
  end

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  def visit_macd_indicator
    visit instrument_path(symbol: stock.symbol, macd_periods: [26])
  end

  it "offers no choice between its only period and none" do
    visit indicator_instrument_path(symbol: stock.symbol, kind: :macd, macd_periods: [26])

    expect(page).to have_no_field("macd_periods[]")
  end

  context "as a guest" do
    it "shows the MACD title" do
      visit_macd_indicator

      expect(page).to have_css("#indicator_macd h3", text: I18n.t("assets.show.macd.title"))
    end
  end

  context "as a free user" do
    let(:free_user) { create(:user, confirmed_at: Time.current) }

    before { login_as(free_user, scope: :user) }

    it "shows the MACD title" do
      visit_macd_indicator

      expect(page).to have_css("#indicator_macd h3", text: I18n.t("assets.show.macd.title"))
    end
  end

  context "as a pro user" do
    let(:pro_user) { create(:user, :pro, confirmed_at: Time.current) }

    before { login_as(pro_user, scope: :user) }

    it "shows the MACD title" do
      visit_macd_indicator

      expect(page).to have_css("#indicator_macd h3", text: I18n.t("assets.show.macd.title"))
    end
  end
end
