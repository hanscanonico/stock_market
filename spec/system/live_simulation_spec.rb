# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A simulation while the price moves", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    driven_by(:selenium_chrome_headless)
    travel_to(Time.utc(2026, 12, 23, 17))
    seed_asset_values(create(:stock, symbol: "AAPL", name: "Apple", currency: "USD"), Array.new(4) { |i| Date.new(2026, 9, 22) >> i }) { { close: 100 } }
  end

  it "follows it from the form's answer on", :aggregate_failures do
    visit investment_simulations_path(asset_symbol: "AAPL", amount: 100, start_date: "2026-09-22")
    expect(page).to have_css("#simulation_outcome", text: "would be worth $400 today.")

    fill_in "amount", with: 200
    click_button "Calculate"
    expect(page).to have_css("#simulation_outcome", text: "would be worth $800 today.")

    publish(live_quote("AAPL", price: 150.0))
    expect(page).to have_css("#simulation_outcome", text: "would be worth $1,200 today.")
    expect(page).to have_css("#simulation_outcome .positive", count: 2)
    expect(page).to have_css("#simulation_figures", text: "$150.00")
  end

  it "values the amount after inflation at each price too", :aggregate_failures do
    store_us_prices(Date.new(2026, 9), [100.0, 125.0, 125.0])
    visit investment_simulations_path(asset_symbol: "AAPL", amount: 100, start_date: "2026-09-22")
    expect(page).to have_css("#simulation_outcome", text: "In November 2026 dollars: $425 put in, $400 at the end, −5.9% after inflation.")

    publish(live_quote("AAPL", price: 150.0))
    expect(page).to have_css("#simulation_outcome", text: "In November 2026 dollars: $425 put in, $600 at the end, +41.2% after inflation.")
  end

  it "ends its chart on the amounts written above it, at each price", :aggregate_failures do
    chart_end = "[chart.data.labels.at(-1), ...chart.data.datasets.map(({ data }) => data.at(-1))]"
    publish(live_quote("AAPL", price: 150.0))
    visit investment_simulations_path(asset_symbol: "AAPL", amount: 100, start_date: "2026-09-22")
    expect(page).to have_css("#simulation_outcome", text: "would be worth $600 today.")
    expect(read_price_chart(chart_end)).to eq(["2026-12-23", 400, 600])
    expect(read_price_chart("chart.data.labels")).to eq(%w[2026-09-22 2026-10-22 2026-11-22 2026-12-22 2026-12-23])

    publish(live_quote("AAPL", price: 200.0, at: 1.second.from_now))
    page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
    expect(page).to have_css("#simulation_outcome", text: "would be worth $800 today.")
    expect(read_price_chart(chart_end)).to eq(["2026-12-23", 400, 800])
  end

  it "is read out by a screen reader with each answer of the form, not with each price", :aggregate_failures do
    read_out = "[role=status][data-announcer-target]"
    visit investment_simulations_path(asset_symbol: "AAPL", amount: 100, start_date: "2026-09-22")
    expect(page).to have_css("#live_simulation").and have_css(read_out, exact_text: "", visible: :all)

    fill_in "amount", with: 200
    click_button "Calculate"
    expect(page).to have_css(read_out, text: "would be worth $800 today. $0 (0.0%) on $800 invested", visible: :all)

    publish(live_quote("AAPL", price: 150.0))
    expect(page).to have_css("#simulation_outcome", text: "would be worth $1,200 today.")
    expect(page).to have_no_css(read_out, text: "$1,200", visible: :all)
  end
end
