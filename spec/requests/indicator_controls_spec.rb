# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Indicator controls" do
  let(:stock) { create(:stock, symbol: "AAPL") }

  before do
    seed_asset_values(stock, [2.days.ago.to_date, 1.day.ago.to_date]) { |_date, i| { close: 150.0 + i } }
    sign_in create(:user, :pro, confirmed_at: Time.current)
  end

  it "colours each period's dot with that period's line colour" do
    get indicator_instrument_path(stock.symbol, kind: :sma)

    dots = response.parsed_body.css(".indicator-chip .indicator-color-dot").pluck("style")
    expect(dots).to eq([
      "--dot-color: rgb(255, 165, 0)",
      "--dot-color: rgb(153, 102, 255)",
      "--dot-color: rgb(255, 99, 132)",
      "--dot-color: rgb(54, 162, 235)"
    ])
  end

  context "with a setting larger than any stored history" do
    let(:huge) { (10**20).to_s }
    let(:settings) do
      { ichimoku: { senkou_b: huge }, keltner_channels: { ema_period: huge }, supertrend: { atr_period: huge } }
    end

    before do
      fx_pair = create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
      dates = (3..40).map { |i| i.days.ago.to_date }
      seed_asset_values(stock, dates) { |_date, i| { close: 150.0 + i } }
      seed_asset_values(fx_pair, dates) { { close: 1.1, open: 1.1, high: 1.1, low: 1.1 } }
    end

    it "draws every such indicator, converted or not" do
      settings.to_a.product([nil, "EUR"]).each do |(kind, params), currency|
        query = { "#{kind}_enabled" => "1", "#{kind}_params" => params,
                  "start_date" => 10.days.ago.to_date, "display_currency" => currency }
        get indicator_instrument_path(stock.symbol, kind: kind), params: query

        expect(response).to have_http_status(:ok), "#{kind} #{currency.inspect}"
      end
    end
  end
end
