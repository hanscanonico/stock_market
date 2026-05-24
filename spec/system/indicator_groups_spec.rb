# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Indicator groups in the picker", type: :system do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user) }

  before do
    driven_by(:rack_test)
    create(:stock_value, asset: stock, date: 1.day.ago.to_date,
                         close: 150.0, open: 149.0, high: 151.0, low: 148.0)
    login_as(user, scope: :user)
  end

  it "renders seven group labels in the picker" do
    visit instrument_path(symbol: stock.symbol)

    expected = %i[trend momentum volatility volume moving_average price_representation levels]
               .map { |g| I18n.t("indicator_groups.#{g}") }

    headers = page.all(".indicator-picker-group-label").map(&:text)
    expect(headers).to eq(expected)
  end

  it "places SMA and EMA rows inside the Trend group" do
    visit instrument_path(symbol: stock.symbol)

    trend_label = I18n.t("indicator_groups.trend")
    trend_group = page.find(".indicator-picker-group-label", text: trend_label).ancestor(".indicator-picker-group")
    within(trend_group) do
      expect(page).to have_css("[data-abbr='sma']")
      expect(page).to have_css("[data-abbr='ema']")
    end
  end

  it "places RSI, MACD, and Stochastic inside the Momentum group" do
    visit instrument_path(symbol: stock.symbol)

    momentum_label = I18n.t("indicator_groups.momentum")
    momentum_group = page.find(".indicator-picker-group-label", text: momentum_label).ancestor(".indicator-picker-group")
    within(momentum_group) do
      expect(page).to have_css("[data-abbr='rsi']")
      expect(page).to have_css("[data-abbr='macd']")
      expect(page).to have_css("[data-abbr='stoch']")
    end
  end

  it "places Bollinger Bands and ATR inside the Volatility group" do
    visit instrument_path(symbol: stock.symbol)

    vol_label = I18n.t("indicator_groups.volatility")
    vol_group = page.find(".indicator-picker-group-label", text: vol_label).ancestor(".indicator-picker-group")
    within(vol_group) do
      expect(page).to have_css("[data-abbr='bb']")
      expect(page).to have_css("[data-abbr='atr']")
    end
  end
end
