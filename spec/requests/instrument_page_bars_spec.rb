# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Instrument page bars" do
  let(:asset) { create(:stock, symbol: "AAPL", currency: "USD") }

  before do
    rows = (1..40).map do |i|
      { asset_id: asset.id, date: Date.new(2026, 1, 1) + i, open: 100, high: 110, low: 90, close: 100 + i,
        volume: 1_000, created_at: Time.current, updated_at: Time.current }
    end
    Assets::Value.insert_all(rows)
  end

  def bars_built_by(path)
    count = 0
    counter = lambda do |*, payload|
      count += payload[:record_count] if payload[:class_name] == "Assets::Value"
    end
    ActiveSupport::Notifications.subscribed(counter, "instantiation.active_record") { get path }
    count
  end

  it "builds only the first and last bars of the window" do
    expect(bars_built_by("/instruments/AAPL")).to eq(2)
    expect(response.parsed_body.at_css(".asset-hero-caption").text.squish).to end_with("40")
  end

  it "builds no more for a currency it cannot be shown in" do
    expect(bars_built_by("/instruments/AAPL?display_currency=EUR")).to eq(2)
  end

  it "shows the bar of a one-day window, which has no change to report" do
    get "/instruments/AAPL?start_date=2026-01-05&end_date=2026-01-05"

    latest, statistics = response.parsed_body.css(".stats-grid .stat-body").map { it.text.squish }
    expect(latest).to include("$104.00")
    expect(statistics).to eq(I18n.t("assets.show.stats.need_data"))
  end
end
