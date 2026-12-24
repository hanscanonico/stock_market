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

  def texts(root, ids) = ids.map { |id| root.at_css("##{id}").text.squish }
  def page_figures(*ids) = texts(response.parsed_body, ids)
  def followed = response.parsed_body.at_css("#live_simulation")&.[]("data-live-quotes-url-value")

  def update(url)
    get url, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    return {} if response.body.empty?

    response.parsed_body.css("turbo-stream").to_h { |stream| [stream["target"], stream.at_css("template").text.squish] }
  end

  it "ends at the current price, then follows it", :aggregate_failures do
    publish(live_quote("AAPL", price: 220.0, previous_close: 200.0))
    simulate
    expect(page_figures("simulation_figures", "simulation_final_price"))
      .to eq(["Total Invested $300.00 Final Value $550.00 Gain / Loss +$250.00 Return +83.33%", "$220.00 Live"])

    publish(live_quote("AAPL", price: 100.0, previous_close: 200.0, at: 1.second.from_now))
    expect(update(followed)).to eq("simulation_figures" => "Total Invested $300.00 Final Value $250.00 Gain / Loss -$50.00 Return -16.67%",
                                   "simulation_final_price" => "$100.00 Live")
    expect(response.headers).to include("X-Next-Update" => "30", "X-Robots-Tag" => "noindex")
  end

  it "leaves out the price outside the session, which the value doesn't use", :aggregate_failures do
    travel_to Time.utc(2026, 12, 23, 23)
    publish(live_quote("AAPL", price: 220.0, previous_close: 200.0, at: 2.hours.ago, opens_at: 8.hours.ago, closes_at: 2.hours.ago,
                               extended: extended_hours(:after, price: 230.0, at: 1.minute.ago)))
    simulate

    expect(page_figures("simulation_final_price")).to eq(["$220.00 Close Dec 23, 2026"])
    expect(update(followed)["simulation_final_price"]).to eq("$220.00 Close Dec 23, 2026")
  end

  it "asks for the prices as a browser opens the page" do
    simulate(comparison_asset_symbol: "MSFT", headers: { "Sec-Fetch-Dest" => "document" })

    expect(enqueued_jobs.sole["arguments"].first).to contain_exactly("AAPL", "MSFT")
  end

  it "follows both assets of a comparison and what sets them apart", :aggregate_failures do
    simulate(comparison_asset_symbol: "MSFT")
    expect(page_figures("simulation_differences")).to eq(["Return Difference: +0.00% Value Difference: +$0.00"])

    publish(live_quote("AAPL", price: 220.0, previous_close: 200.0), live_quote("MSFT", price: 210.0, previous_close: 200.0))
    expect(update(followed)).to include("simulation_comparison_figures" => "Total Invested $300.00 Final Value $525.00 Gain / Loss +$225.00 Return +75.00%",
                                        "simulation_differences" => "Return Difference: +8.33% Value Difference: +$25.00")
  end

  it "keeps saying why two currencies have no difference in value", :aggregate_failures do
    Asset.find_by(symbol: "MSFT").update!(currency: "EUR")
    simulate(locale: :fr, comparison_asset_symbol: "MSFT")
    publish(live_quote("AAPL", price: 220.0, previous_close: 200.0), live_quote("MSFT", price: 210.0, previous_close: 200.0))

    differences = update(followed)["simulation_differences"]
    expect(differences).to include("devises")
    expect(differences).not_to include("Différence de valeur")
  end

  it "ends at the current price, then follows it, with today as its end", :aggregate_failures do
    publish(live_quote("AAPL", price: 220.0, previous_close: 200.0))
    simulate(end_date: "2026-12-23")
    expect(page_figures("simulation_figures", "simulation_final_price"))
      .to eq(["Total Invested $300.00 Final Value $550.00 Gain / Loss +$250.00 Return +83.33%", "$220.00 Live"])

    publish(live_quote("AAPL", price: 100.0, previous_close: 200.0, at: 1.second.from_now))
    expect(update(followed)["simulation_final_price"]).to eq("$100.00 Live")
  end

  it "keeps the close of an earlier end", :aggregate_failures do
    publish(live_quote("AAPL", price: 220.0, previous_close: 200.0))
    simulate(end_date: "2026-12-22")

    expect(page_figures("simulation_final_price")).to eq(["$200.00"])
    expect(followed).to be_nil
  end

  it "keeps the last close on the day of a split, for the price as for the value", :aggregate_failures do
    publish(live_quote("AAPL", price: 22.0, previous_close: 20.0))
    simulate
    figures = ["Total Invested $300.00 Final Value $500.00 Gain / Loss +$200.00 Return +66.67%", "$200.00"]

    expect(page_figures("simulation_figures", "simulation_final_price")).to eq(figures)
    expect(update(followed).values).to eq(figures)
  end

  it "stays at the last close without a quote, and says which day it is" do
    simulate

    expect(page_figures("simulation_final_price")).to eq(["$200.00 Close Dec 22, 2026"])
  end

  it "rounds as the page does" do
    publish(live_quote("AAPL", price: 180.022, previous_close: 200.0))
    simulate
    figures = page_figures("simulation_figures")

    expect(figures.sole).to include("Final Value $450.06")
    expect(update(followed)["simulation_figures"]).to eq(figures.sole)
  end

  context "with a newer close stored since" do
    def store(**bar)
      seed_asset_values(Asset.find_by(symbol: "AAPL"), [Date.new(2026, 12, 23)]) { bar }
    end

    it "goes on from it" do
      simulate
      store(close: 220)

      expect(update(followed)).to include("simulation_final_price" => "$220.00 Close Dec 23, 2026",
                                          "simulation_figures" => a_string_including("Final Value $550.00"))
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

    [forged, live_simulation_path(holdings: "nope"), "/live-simulation?holdings[]=1"].each do |url|
      expect(update(url)).to be_empty
    end
  end

  it "keeps the close with the switch off", :aggregate_failures do
    Flipper.disable(:live_quotes)
    simulate

    expect(page_figures("simulation_final_price")).to eq(["$200.00 Close Dec 22, 2026"])
    expect(followed).to be_nil
  end
end
