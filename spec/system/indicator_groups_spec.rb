# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Indicator groups on the asset show page", type: :system do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  before do
    driven_by(:rack_test)
    create(:stock_value, asset: stock, date: 1.day.ago.to_date,
                         close: 150.0, open: 149.0, high: 151.0, low: 148.0)
  end

  it "renders seven group sections in the expected order" do
    visit instrument_path(symbol: stock.symbol)

    headers = page.all(".indicator-group .indicator-group-header").map(&:text)
    expect(headers).to eq([
      I18n.t("indicator_groups.trend"),
      I18n.t("indicator_groups.momentum"),
      I18n.t("indicator_groups.volatility"),
      I18n.t("indicator_groups.volume"),
      I18n.t("indicator_groups.moving_average"),
      I18n.t("indicator_groups.price_representation"),
      I18n.t("indicator_groups.levels")
    ])
  end

  it "places SMA and EMA inside the Trend section" do
    visit instrument_path(symbol: stock.symbol)

    within(:xpath, "//section[.//p[normalize-space()='#{I18n.t('indicator_groups.trend')}']]") do
      expect(page).to have_css("turbo-frame#indicator_sma")
      expect(page).to have_css("turbo-frame#indicator_ema")
    end
  end

  it "places RSI, MACD, and Stochastic inside the Momentum section" do
    visit instrument_path(symbol: stock.symbol)

    within(:xpath, "//section[.//p[normalize-space()='#{I18n.t('indicator_groups.momentum')}']]") do
      expect(page).to have_css("turbo-frame#indicator_rsi")
      expect(page).to have_css("turbo-frame#indicator_macd")
      expect(page).to have_css("turbo-frame#indicator_stochastic")
    end
  end

  it "places Bollinger Bands and ATR inside the Volatility section" do
    visit instrument_path(symbol: stock.symbol)

    within(:xpath, "//section[.//p[normalize-space()='#{I18n.t('indicator_groups.volatility')}']]") do
      expect(page).to have_css("turbo-frame#indicator_bollinger_bands")
      expect(page).to have_css("turbo-frame#indicator_atr")
    end
  end

  it "leaves no indicator outside a group section" do
    visit instrument_path(symbol: stock.symbol)

    %w[sma ema rsi macd stochastic bollinger_bands atr].each do |kind|
      expect(page).to have_css(".indicator-group turbo-frame#indicator_#{kind}")
    end
  end
end
