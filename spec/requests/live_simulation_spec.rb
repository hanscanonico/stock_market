# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A simulation at the current price" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:last_close) { Date.new(2026, 12, 22) }

  # 100 a month from October 1 buys 1 share at 100, 1 at 100 and 0.5 at 200: 2.5 shares for 300.
  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    %w[AAPL MSFT].each { |symbol| seed_monthly(create(:stock, symbol: symbol, currency: "USD")) }
  end

  def seed_monthly(asset)
    prices = { Date.new(2026, 10, 1) => 100, Date.new(2026, 11, 1) => 100, Date.new(2026, 12, 1) => 200, last_close => 200 }
    seed_asset_values(asset, prices.keys) { |date, _i| { close: prices.fetch(date) } }
  end

  def simulate(locale: nil, headers: {}, **params)
    get investment_simulations_path(asset_symbol: "AAPL", amount: 100, start_date: "2026-10-01", locale: locale, **params), headers: headers
  end

  def on_the_page
    %w[simulation_outcome simulation_figures].index_with { |id| response.parsed_body.at_css("##{id}").text.squish }
  end

  def followed = response.parsed_body.at_css("#live_simulation")&.[]("data-live-quotes-url-value")

  def update(url)
    get url, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    return {} if response.body.empty?

    response.parsed_body.css("turbo-stream").to_h { |stream| [stream["target"], stream.at_css("template").text.squish] }
            .except("simulation_chart_end")
  end

  # The day and the amounts that the lines of the chart end on.
  def chart_end
    mark = response.parsed_body.at_css("#simulation_chart_end")
    [mark["data-date"], *(JSON.parse(mark["data-amounts"]).values if mark["data-amounts"])]
  end

  # No close is 10% under a higher one: the $300 would have waited all along.
  def worth(value, gain, price, waiting = "40.0% less")
    { "simulation_outcome" => "$100 a month in Apple since October 2026 would be worth #{value} today. #{gain} on $300 invested " \
                              "Waiting each time for a price 10% below the highest so far would have left you with #{waiting}. " \
                              "The money that waits earns no interest here, and only closing prices count.",
      "simulation_figures" => "Purchases 3 Quantity held 2.5 Average price paid $120.00 Price today #{price}" }
  end

  [nil, "2026-12-23"].each do |end_date|
    it "ends at the current price, then follows it, #{end_date ? 'with today as its end' : 'without an end'}", :aggregate_failures do
      publish(live_quote("AAPL", price: 220.0, previous_close: 200.0))
      simulate(end_date: end_date)
      expect(on_the_page).to eq(worth("$550", "+$250 (+83.3%)", "$220.00 Live", "45.5% less"))

      publish(live_quote("AAPL", price: 100.0, previous_close: 200.0, at: 1.second.from_now))
      expect(update(followed)).to eq(worth("$250", "−$50 (−16.7%)", "$100.00 Live", "20.0% more"))
      expect(response.headers).to include("X-Next-Update" => "30", "X-Robots-Tag" => "noindex")
    end
  end

  context "with US consumer prices" do
    before { store_us_prices(Date.new(2026, 10), [100.0, 125.0]) }

    it "sends the figures after inflation to a page that has their notes, and to none opened before them", :aggregate_failures do
      simulate
      url = followed
      publish(live_quote("AAPL", price: 220.0, previous_close: 200.0))
      expect(update(url)["simulation_outcome"]).to include("In today's dollars: $325 put in, $550 at the end, +69.2% after inflation.")

      verifier = Investments::LiveSimulation.verifier
      before_them = verifier.generate(verifier.verified(Rack::Utils.parse_query(URI(url).query)["holdings"]).first(3))
      outcome = update(live_simulation_path(holdings: before_them))["simulation_outcome"]
      expect(outcome).to include("$550")
      expect(outcome).not_to include("inflation")
    end
  end

  it "holds the name of an index together in the sentence that a live price replaces", :aggregate_failures do
    seed_monthly(create(:index, symbol: "^GSPC", name: "S&P 500", currency: "USD"))
    publish(live_quote("^GSPC", price: 210.0, previous_close: 200.0))
    simulate(asset_symbol: "^GSPC")
    update(followed)

    expect(response.media_type).to eq("text/vnd.turbo-stream.html")
    expect(response.body).to include('<span class="nowrap">S&amp;P 500</span>')
  end

  it "follows a single purchase too", :aggregate_failures do
    publish(live_quote("AAPL", price: 220.0, previous_close: 200.0))
    simulate(frequency: "once")
    expect(on_the_page["simulation_outcome"]).to start_with("$100 in Apple since October 1, 2026 would be worth $220 today.")

    publish(live_quote("AAPL", price: 150.0, previous_close: 200.0, at: 1.second.from_now))
    expect(update(followed)).to eq(
      "simulation_outcome" => "$100 in Apple since October 1, 2026 would be worth $150 today. +$50 (+50.0%) on $100 invested",
      "simulation_figures" => "Quantity held 1 Price paid $100.00 Price today $150.00 Live"
    )
  end

  it "keeps the day of each of two single purchases that start apart" do
    late = create(:stock, symbol: "LATE", currency: "USD")
    seed_asset_values(late, [Date.new(2026, 11, 2), last_close]) { { close: 100 } }
    simulate(frequency: "once", comparison_asset_symbol: "LATE")

    expect([on_the_page, update(followed)].pluck("simulation_figures"))
      .to all(start_with("Figure AAPLLATE Bought on October 1, 2026November 2, 2026 Invested"))
  end

  it "marks its price for the colour of a change" do
    publish(live_quote("AAPL", price: 220.0, previous_close: 200.0))
    simulate

    expect(response.parsed_body.at_css("#simulation_figures [data-price]").text).to eq("$220.00")
  end

  it "leaves out the price outside the session, which the value doesn't use", :aggregate_failures do
    travel_to Time.utc(2026, 12, 23, 23)
    publish(live_quote("AAPL", price: 220.0, previous_close: 200.0, at: 2.hours.ago, opens_at: 8.hours.ago, closes_at: 2.hours.ago,
                               extended: extended_hours(:after, price: 230.0, at: 1.minute.ago)))
    simulate

    expect(on_the_page["simulation_figures"]).to end_with("$220.00 Close Dec 23")
    expect(update(followed)["simulation_figures"]).to end_with("$220.00 Close Dec 23")
  end

  it "ends its chart on the amounts of the page, then on those of the new price", :aggregate_failures do
    publish(live_quote("AAPL", price: 220.0, previous_close: 200.0))
    simulate
    expect(chart_end).to eq(["2026-12-23", 300.0, 550.0])

    publish(live_quote("AAPL", price: 100.0, previous_close: 200.0, at: 1.second.from_now))
    update(followed)
    expect(chart_end).to eq(["2026-12-23", 300.0, 250.0])
  end

  it "ends the chart of two assets on the newest of their days", :aggregate_failures do
    publish(live_quote("MSFT", price: 220.0, previous_close: 200.0))
    simulate(comparison_asset_symbol: "MSFT")
    expect(chart_end).to eq(["2026-12-23", 300.0, 500.0, 550.0])

    Asset.find_by(symbol: "AAPL").update_columns(current_price_date: Date.new(2026, 12, 12))
    simulate(comparison_asset_symbol: "MSFT")
    expect(chart_end).to eq([nil])
  end

  it "asks for the prices as a browser opens the page" do
    simulate(comparison_asset_symbol: "MSFT", headers: { "Sec-Fetch-Dest" => "document" })

    expect(enqueued_jobs.sole["arguments"].first).to contain_exactly("AAPL", "MSFT")
  end

  it "follows both assets of a comparison, the better one first", :aggregate_failures do
    simulate(comparison_asset_symbol: "MSFT")
    publish(live_quote("AAPL", price: 210.0, previous_close: 200.0), live_quote("MSFT", price: 220.0, previous_close: 200.0))
    updated = update(followed)

    expect(updated["simulation_outcome"])
      .to eq("$100 a month since October 2026 would have returned 83.3% in Microsoft and 75.0% in Apple.")
    expect(updated["simulation_figures"])
      .to start_with("Figure AAPLMSFT Invested $300$300 Worth today $525$550 Gain or loss +$225+$250 Return +75.0%+83.3%")
      .and end_with("Price today $210.00 Live $220.00 Live")
  end

  it "keeps the language and the frequency of the page", :aggregate_failures do
    simulate(locale: :fr, frequency: "yearly")
    publish(live_quote("AAPL", price: 220.0, previous_close: 200.0))

    outcome = update(followed)["simulation_outcome"].tr("\u00a0\u202f", " ")
    expect(outcome).to include("100 $ par an").and include("220 $").and include("+120 $ (+120,0 %)")
  end

  it "keeps the close of an earlier end", :aggregate_failures do
    publish(live_quote("AAPL", price: 220.0, previous_close: 200.0))
    simulate(end_date: "2026-12-22")

    expect(on_the_page["simulation_figures"]).to end_with("Price on December 22, 2026 $200.00")
    expect([followed, *chart_end]).to eq([nil, nil])
  end

  it "keeps the last close on the day of a split, for the price as for the value", :aggregate_failures do
    publish(live_quote("AAPL", price: 22.0, previous_close: 20.0))
    simulate

    expect(on_the_page).to eq(worth("$500", "+$200 (+66.7%)", "$200.00"))
    expect(update(followed)).to eq(worth("$500", "+$200 (+66.7%)", "$200.00"))
  end

  it "stays at the last close without a quote, and says which day it is" do
    simulate

    expect(on_the_page).to eq(worth("$500", "+$200 (+66.7%)", "$200.00 Close Dec 22"))
  end

  it "rounds as the page does", :aggregate_failures do
    publish(live_quote("AAPL", price: 180.022, previous_close: 200.0))
    simulate
    page = on_the_page

    expect(page["simulation_outcome"]).to include("would be worth $450.06 today")
    expect(update(followed)).to eq(page)
  end

  context "with a newer close stored since" do
    def store(**bar)
      seed_asset_values(Asset.find_by(symbol: "AAPL"), [Date.new(2026, 12, 23)]) { bar }
    end

    it "goes on from it" do
      simulate
      store(close: 220)

      expect(update(followed)).to eq(worth("$550", "+$250 (+83.3%)", "$220.00 Close Dec 23", "45.5% less"))
      expect(chart_end).to eq(["2026-12-23", 300.0, 550.0])
    end

    it "stops after a split, as a share is no longer what it was", :aggregate_failures do
      simulate
      store(close: 20, stock_splits: 10)

      expect(update(followed)).to be_empty
      expect(response).to have_http_status(:no_content)
      expect(response.headers["X-Next-Update"]).to be_nil
    end
  end

  it "stops after a split that the source reports late, on a day already stored" do
    simulate
    Asset.find_by(symbol: "AAPL").asset_values.find_by(date: last_close).update!(stock_splits: 2)

    expect(update(followed)).to be_empty
  end

  it "stops without the asset, or without its last close", :aggregate_failures do
    simulate(comparison_asset_symbol: "MSFT")
    address = followed
    Asset.find_by(symbol: "AAPL").update_columns(current_price: nil, current_price_date: nil)
    expect(update(address)).to be_empty

    Asset.find_by(symbol: "MSFT").destroy!
    expect(update(address)).to be_empty
  end

  it "answers for nothing but the pages' own holdings", :aggregate_failures do
    simulate
    forged = followed.sub(/holdings=./, "holdings=x")
    before_waiting = Rails.application.message_verifier("simulation_holdings")
                          .generate(["100.0", "monthly", [["AAPL", "300.0", "2.5", 3, "2026-10-01", 0]]])

    [forged, *["nope", before_waiting].map { live_simulation_path(holdings: it) }, "/live-simulation?holdings[]=1"].each do |url|
      expect(update(url)).to be_empty
    end
  end

  it "ends on the last close of a stock that is gone, and follows no price", :aggregate_failures do
    gone = create(:stock, symbol: "GONE", currency: "USD")
    seed_asset_values(gone, [Date.new(2026, 10, 1), Date.new(2026, 11, 13)]) { |_date, i| { close: 100 * (i + 1) } }
    simulate(asset_symbol: "GONE")

    expect(on_the_page["simulation_outcome"]).to include("would have been worth $400 on November 13, 2026")
    expect(on_the_page.values.join).not_to include("today")
    expect(followed).to be_nil
    expect(response.parsed_body.at_css("input[name='end_date']")["value"]).to eq("2026-12-23")
    expect(response.parsed_body.text.scan("The symbol GONE is no longer quoted").size).to eq(1)
  end
end
