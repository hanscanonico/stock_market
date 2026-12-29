# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Indicator groups in the picker" do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user) }

  before do
    driven_by(:rack_test)
    create(:stock_value, asset: stock, date: 1.day.ago.to_date,
                         close: 150.0, open: 149.0, high: 151.0, low: 148.0)
    login_as(user, scope: :user)
  end

  it "renders the label of each group in the picker, the first ones to try above" do
    visit instrument_path(symbol: stock.symbol)

    expected = %i[starters trend momentum volatility volume moving_average price_representation levels]
               .map { |g| I18n.t("indicator_groups.#{g}") }

    headers = page.all(".indicator-picker-group-label").map(&:text)
    expect(headers).to eq(expected)
  end

  it "places each indicator once, in the group of its label", :aggregate_failures do
    visit instrument_path(symbol: stock.symbol)

    { starters: %w[sma rsi macd bb], trend: %w[ema adx], momentum: %w[stoch], volatility: %w[atr] }.each do |group, abbreviations|
      label = I18n.t("indicator_groups.#{group}")
      within(find(".indicator-picker-group-label", text: label).ancestor(".indicator-picker-group")) do
        abbreviations.each { |abbreviation| expect(page).to have_css("[data-abbr='#{abbreviation}']", count: 1) }
      end
    end
    expect(page).to have_css(".indicator-picker-row", count: IndicatorConfig::REGISTRY.size)
  end
end
