# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Five days of prices" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:html) { response.parsed_body }
  # Two sessions in New York, with a night of 17 hours and a half between them.
  let(:points) { [[22, 14], [22, 17], [22, 20], [23, 14], [23, 17]].zip([100.0, 101.0, 104.0, 98.0, 99.0]).map { |(day, hour), price| [Time.utc(2026, 12, day, hour, 45).to_i, price] } }

  before do
    travel_to Time.utc(2026, 12, 23, 20, 45)
    create(:stock, symbol: "AAPL", name: "Apple", currency: "USD", current_price: 104, current_price_date: Date.new(2026, 12, 22))
    publish(live_quote("AAPL", price: 102.5, previous_close: 104.0))
  end

  def ask(path = "/instruments/AAPL/live-quote", **params)
    get path, params: params, headers: { "Accept" => "text/vnd.turbo-stream.html" }
  end

  it "asks for them only once somebody wants to see them, and keeps their place", :aggregate_failures do
    ask
    expect(RefreshWeekPricesJob).not_to have_been_enqueued

    ask(period: "week")
    expect(RefreshWeekPricesJob).to have_been_enqueued.with("AAPL").once
    expect(response.headers["X-Next-Update"]).to eq("1")
    expect(html.at_css(".day-chart.is-expected").text).to be_empty
  end

  it "draws them without the nights, and stops at the current price", :aggregate_failures do
    LiveQuotes::WeekBoard.write(live_week("AAPL", [*points, [5.minutes.from_now.to_i, 140.0]]))
    ask(period: "week")

    expect(html.at_css(".day-chart-line")["points"]).to eq("0.0,66.7 60.0,50.0 120.0,0.0 180.0,100.0 240.0,83.3 300.0,25.0")
    expect(html.at_css(".day-chart-previous")["y1"]).to eq("66.7")
    expect(html.at_css(".day-chart")["class"]).to include("is-positive")
    expect(html.css(".day-chart-day").pluck("x1")).to eq(["180.0"])
    expect(html.at_css(".day-chart-caption").text.squish).to eq("Dec 22 First price shown Dec 23")
    expect(html.at_css(".chart-periods .positive").text.squish).to eq("+2.50% over 5 days")
    expect(html.at_css("svg")["aria-label"]).to eq("Price over five days of trading: from $100.00 on Dec\u00A022 to $102.50")
    expect(response.headers["X-Next-Update"]).to eq("15")
  end

  it "speaks French, and gives a rate's change in points", :aggregate_failures do
    create(:interest_rate, symbol: "^TNX", currency: "USD", current_price_date: Date.new(2026, 12, 22))
    publish(live_quote("^TNX", price: 4.25))
    LiveQuotes::WeekBoard.write(live_week("^TNX", points.map { |at, price| [at, price / 25] }))
    ask("/fr/instruments/%5ETNX/live-quote", period: "week")

    expect(html.at_css(".chart-periods .positive").text.squish).to eq("+0.25 pt sur 5 jours")
    expect(html.css(".chart-period").map { |button| [button.text, button["aria-pressed"]] }).to eq([["1 jour", "false"], ["5 jours", "true"]])
  end

  it "doesn't call a change too small to be written a fall" do
    publish(live_quote("AAPL", price: 99.999))
    LiveQuotes::WeekBoard.write(live_week("AAPL", points))
    ask(period: "week")

    expect(html.at_css(".chart-periods .unchanged").text.squish).to eq("0.00% over 5 days")
  end

  it "says so if there are too few to draw, and leaves the way back to the day", :aggregate_failures do
    LiveQuotes::WeekBoard.write(live_week("AAPL", points.first(2)))
    ask(period: "week")

    expect(html.at_css(".day-chart").text).to eq("Prices over five days aren't available right now.")
    expect(html.css(".chart-period").pluck("data-live-quotes-url-param"))
      .to eq(["/instruments/AAPL/live-quote", "/instruments/AAPL/live-quote?period=week"])
  end
end
