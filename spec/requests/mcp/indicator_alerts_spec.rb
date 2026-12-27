# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Indicator alerts through MCP" do
  let(:user) { create(:user) }
  let(:token) { token_of(user) }
  let(:oversold) { { symbol: "AAPL", indicator: "rsi", comparator: "is_below", threshold: 30 } }
  let!(:apple) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

  before { seed_asset_values(apple, ((Date.current - 90)..Date.yesterday).select(&:on_weekday?).last(60)) { |_, index| { close: 200 + index } } }

  it "creates one, which the site then shows", :aggregate_failures do
    expect(ask("create_indicator_alert", **oversold))
      .to include("alert" => "created", "symbol" => "AAPL", "goes_off_if" => "RSI (14) is below 30", "status" => "active", "goes_off" => "each time",
                  "stands_at" => a_string_including("RSI (14) at 100"), "as_of" => Date.current.prev_weekday.iso8601)

    sign_in user
    get indicator_alerts_path
    expect(main_text).to include("Apple Inc.", "RSI (14) is below 30")
  end

  it "goes off once if asked, and can compare with the price or another indicator", :aggregate_failures do
    user.update!(plan: "pro")

    expect(ask("create_indicator_alert", symbol: "AAPL", indicator: "sma", period: 50, comparator: "crosses_below", compare_indicator: "price", once: true))
      .to include("goes_off_if" => "Price (close) crosses above SMA (50)", "goes_off" => "once")
    expect(ask("create_indicator_alert", symbol: "AAPL", indicator: "sma", period: 50, comparator: "crosses_above",
                                         compare_indicator: "sma", compare_period: 200)["goes_off_if"]).to eq("SMA (50) crosses above SMA (200)")
  end

  it "lists those of the user alone", :aggregate_failures do
    create(:indicator_alert, asset: apple)
    create(:indicator_alert, user: user, asset: apple, active: false, last_triggered_bar_on: Date.new(2026, 12, 1), last_value: 28.5)
    list = ask("list_indicator_alerts")

    expect(list).to include("total" => 1, "active_alerts" => { "used" => 0, "limit" => 1, "counts" => "price and indicator alerts" })
    expect(list["alerts"].sole).to include("symbol" => "AAPL", "status" => "paused", "last_went_off" => "2026-12-01", "value_then" => 28.5)
  end

  it "says why the plan paused one, until the plan has no limit", :aggregate_failures do
    create(:indicator_alert, user: user, asset: apple, active: false, paused_by_plan: true)
    expect(ask("list_indicator_alerts")["alerts"].sole).to include("status" => "paused", "paused_because" => "the free plan keeps 1 on")

    user.update!(plan: "pro")
    expect(ask("list_indicator_alerts")["alerts"].sole).not_to include("paused_because")
  end

  it "refuses a second active alert on the free plan, and creates nothing", :aggregate_failures do
    create(:price_alert, user: user, asset: apple)
    expect(refusal_of("create_indicator_alert", **oversold)).to include("the free plan has 1 active alert", "http://www.example.com/pricing")
    expect(IndicatorAlert.count).to eq(0)
  end

  it "says what a condition lacks", :aggregate_failures do
    expect(refusal_of("create_indicator_alert", symbol: "AAPL", indicator: "rsi", comparator: "is_below")).to eq("No alert was created: The comparison needs a number or an indicator")

    expect(ask("create_indicator_alert", **oversold, indicator: "macd")).to include("macd, signal, histogram")
    expect(IndicatorAlert.count).to eq(0)
  end
end
