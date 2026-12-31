# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The alerts that the guides name" do
  let!(:assets) do
    { "AAPL" => create(:stock, symbol: "AAPL"), "^GSPC" => create(:index, symbol: "^GSPC"), "^VIX" => create(:index, symbol: "^VIX"), "BTC-USD" => create(:crypto, symbol: "BTC-USD") }
  end

  def links(id, locale)
    get "#{'/fr' if locale == :fr}/articles/#{Article.find(id).slug(locale)}"
    response.parsed_body.css(".article-content a[rel=nofollow]").map { |link| URI(link["href"]) }
  end

  def settings(uri) = Rack::Utils.parse_query(uri.query)

  def conditions(...)
    links(...).select { |uri| uri.path.end_with?(new_indicator_alert_path) }
              .map { |uri| ApplicationController.helpers.alert_condition_summary(IndicatorAlert.new(settings(uri))) }
  end

  { "bull-vs-bear-market" => ["Price (close) crosses below SMA (200)"],
    "bollinger-bands" => ["Price (close) crosses above BB (20) Upper band"],
    "rsi-indicator" => ["RSI (14) crosses below 30"],
    "moving-averages-sma-vs-ema" => ["SMA (50) crosses above SMA (200)"],
    "macd-indicator" => ["MACD line crosses above MACD Signal"],
    "volume-indicators-obv-mfi-cmf" => ["MFI (14) crosses above 80"],
    "best-technical-indicators" => ["Price (close) crosses below SMA (50)"],
    "adx-indicator" => ["ADX (14) crosses above 25"],
    "stochastic-oscillator" => ["Stoch (14) %K crosses above Stoch (14) %D"],
    "stock-alerts-technical-indicators" => ["RSI (14) crosses below 30", "RSI (14) crosses below 30", "RSI (14) crosses above 70",
                                            "Price (close) crosses above SMA (200)", "SMA (50) crosses above SMA (200)", "SMA (50) crosses below SMA (200)", "MACD line crosses above MACD Signal",
                                            "Price (close) crosses above BB (20) Upper band",
                                            "Price (close) crosses above SMA (200)", "Price (close) crosses below SMA (200)"] }.each do |id, expected|
    it "are filled in from #{id}, in both languages", :aggregate_failures do
      expect(conditions(id, :en)).to eq(expected)
      expect(links(id, :fr).map { |uri| settings(uri) }).to eq(links(id, :en).map { |uri| settings(uri) })
    end
  end

  it "are filled in from golden-cross-death-cross for a member, in both languages, as a visitor gets the email at the next cross",
     :aggregate_failures do
    expect(conditions("golden-cross-death-cross", :en)).to be_empty
    expect(response.parsed_body.at_css("#cross-email-any")).to be_present

    login_as(create(:user), scope: :user)
    expect(conditions("golden-cross-death-cross", :en)).to eq(["SMA (50) crosses above SMA (200)", "SMA (50) crosses below SMA (200)"])
    expect(links("golden-cross-death-cross", :fr).map { |uri| settings(uri) })
      .to eq(links("golden-cross-death-cross", :en).map { |uri| settings(uri) })
  end

  it "have the asset that the text names", :aggregate_failures do
    expect(settings(links("bull-vs-bear-market", :en).sole)).to include("asset_id" => assets["^GSPC"].id.to_s)
    expect(settings(links("rsi-indicator", :en).sole)).to include("asset_id" => assets["BTC-USD"].id.to_s)
    %i[en fr].each do |locale|
      expect(settings(links("vix-volatility-index", locale).sole)).to eq("asset_id" => assets["^VIX"].id.to_s, "price" => "30")
    end
    expect(links("stock-alerts-technical-indicators", :en).filter_map { |uri| settings(uri)["asset_id"]&.to_i })
      .to eq(assets.values_at("AAPL", "^GSPC", "^GSPC").map(&:id))
  end

  it "count a member's alerts once for the whole guide" do
    login_as(create(:user, pro_trial_ends_at: 1.day.ago), scope: :user)
    counts = 0
    counter = ->(*, payload) { counts += 1 if payload[:sql].match?(/SELECT COUNT.*FROM "(indicator|price)_alerts"/) }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { links("stock-alerts-technical-indicators", :en) }

    expect(counts).to eq(2)
  end
end
