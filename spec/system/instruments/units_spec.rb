# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The unit of each kind of instrument" do
  include ActiveSupport::Testing::TimeHelpers

  # Fixed: on the second weekday of January, `seed`'s high would be the close the year to date starts from.
  before do
    driven_by(:rack_test)
    travel_to Time.utc(2026, 12, 22, 12)
  end

  # A year of flat closes, then a high, and the last two sessions.
  def seed(factory, symbol, currency, base:, high:, before_last:, last:)
    asset = create(factory, symbol: symbol, currency: currency)
    dates = (Date.current.prev_year(6)..Date.current).select(&:on_weekday?)
    ends = [high, before_last, last]
    seed_asset_values(asset, dates) do |_date, i|
      close = ends.fetch(i - dates.size + 3, base) if i >= dates.size - 3
      close ||= base
      { open: close, high: close, low: close, close: close }
    end
    asset.refresh_price_cache!
  end

  def hero = find(".asset-hero").text.squish
  def returns = all(".returns-value").map { |value| value.text.squish }
  def figures = find(".key-figures").text.squish
  def caption = find_by_id("chart_caption").text.squish
  def chart_heading = find(".chart-container .panel-title").text
  def chart_label = find(".chart-body canvas")["aria-label"]

  it "shows an interest rate in percent and its changes in points", :aggregate_failures do
    seed(:interest_rate, "^TNX", "USD", base: 4, high: 5.31, before_last: 4.98, last: 5.01)
    visit "/instruments/%5ETNX"

    expect(hero).to include("5.01%", "▲ +0.03 pt")
    expect(figures).to include("Previous close 4.98%", "4.00% to 5.31%", "0.30 pt below the high")
    expect(returns.last(2)).to eq(["+1.01 pt", "—"])
    expect(page).to have_css(".returns-value.positive", text: "+1.01")
    expect(caption).to eq("From 4.00% on Dec 22, 2025 to 5.01% on Dec 22, 2026. Daily closes.")
    expect([chart_heading, chart_label]).to eq(["Rate Chart", "^TNX Rate Chart"])
    expect([hero, figures].join).not_to include("$")
  end

  it "calls a rate that barely moved unchanged, without the colour of a fall", :aggregate_failures do
    seed(:interest_rate, "^TNX", "USD", base: 4.988, high: 4.99, before_last: 4.988, last: 4.985)
    visit "/instruments/%5ETNX"

    expect(find(".asset-delta .unchanged")).to have_text("0.00 pt", exact: false).and have_no_text("▲")
    expect(all(".returns-value.unchanged").last.text.squish).to eq("0.00 pt")
    expect(page).to have_no_css(".returns-value.positive, .returns-value.negative")
  end

  it "colours a fall of less than a cent, as a pair shows it", :aggregate_failures do
    seed(:foreign_exchange, "EURUSD=X", "USD", base: 1.0681, high: 1.07, before_last: 1.07, last: 1.0641)
    visit "/instruments/EURUSD=X"

    expect(find(".asset-delta .negative").text.squish).to eq("▼ -$0.0059 (-0.55%)")
    expect(page).to have_css(".returns-value.negative", text: "-0.37%")
  end

  it "keeps the currency of the key figures in a comparison, whose caption is about changes", :aggregate_failures do
    seed(:foreign_exchange, "EURUSD=X", "USD", base: 1.1965, high: 1.2018, before_last: 1.0669, last: 1.0681)
    seed(:interest_rate, "^TNX", "USD", base: 4, high: 5.31, before_last: 4.98, last: 5.01)
    visit "/instruments/EURUSD=X?compare_with=%5ETNX"

    expect(figures).to include("Previous close $1.0669", "$1.0669 to $1.2018")
    expect(caption).to include("changed by -10.73%", "by +25.25%")
  end

  it "shows a currency pair with four decimals", :aggregate_failures do
    seed(:foreign_exchange, "EURUSD=X", "USD", base: 1.1965, high: 1.2018, before_last: 1.0669, last: 1.0681)
    visit "/instruments/EURUSD=X"

    expect(hero).to include("$1.0681", "▲ +$0.0012 (+0.11%)")
    expect(figures).to include("$1.0669 to $1.2018", "11.12% below the high")
    expect(caption).to start_with("From $1.1965 on Dec 22, 2025 to $1.0681 on Dec 22, 2026.")
    expect(chart_heading).to eq("Price Chart")
  end

  it "names the chart of a rate and of a pair in French", :aggregate_failures do
    seed(:interest_rate, "^TNX", "USD", base: 4, high: 5.31, before_last: 4.98, last: 5.01)
    seed(:foreign_exchange, "USDJPY=X", "JPY", base: 160, high: 163, before_last: 160.2, last: 160.35)

    visit "/fr/instruments/%5ETNX"
    expect([chart_heading, chart_label]).to eq(["Graphique du taux", "Taux ^TNX"])
    visit "/fr/instruments/USDJPY=X"
    expect([chart_heading, chart_label]).to eq(["Graphique des prix", "USDJPY=X, graphique des prix"])
    expect(caption).to eq("De 160,00 ¥ le 22 décembre 2025 à 160,35 ¥ le 22 décembre 2026. Clôtures quotidiennes.")
  end

  it "counts a converted index in money, over its chart too", :aggregate_failures do
    seed(:foreign_exchange, "EURUSD=X", "USD", base: 1.25, high: 1.25, before_last: 1.25, last: 1.25)
    seed(:index, "^GSPC", "USD", base: 5000, high: 6000, before_last: 5900, last: 5950)
    login_as(create(:user, :pro), scope: :user)
    visit "/instruments/%5EGSPC?display_currency=EUR"

    expect(chart_heading).to eq("Price Chart")
    expect(caption).to start_with("From €4,000.00 on Dec 22, 2025 to €4,760.00 on Dec 22, 2026.")
  end

  it "shows an index in points, in French too", :aggregate_failures do
    seed(:index, "^FCHI", "EUR", base: 8000, high: 8726.03, before_last: 8154.8, last: 8221.56)
    visit "/fr/instruments/%5EFCHI"

    expect(hero).to include("8 221,56", "▲ +66,76 (+0,82 %)")
    expect(figures).to include("8 000,00 à 8 726,03")
    expect([hero, figures].join).not_to include("€")
    expect(chart_heading).to eq("Niveau de l'indice, en points")
  end

  it "offers to convert an index, but not a rate", :aggregate_failures do
    seed(:foreign_exchange, "EURUSD=X", "USD", base: 1.1965, high: 1.2018, before_last: 1.0669, last: 1.0681)
    seed(:interest_rate, "^TNX", "USD", base: 4, high: 5.31, before_last: 4.98, last: 5.01)
    seed(:index, "^GSPC", "USD", base: 5000, high: 6000, before_last: 5900, last: 5950)
    login_as(create(:user, :pro), scope: :user)

    visit "/instruments/%5EGSPC"
    open_chart_settings
    expect(page).to have_field("display_currency")
    visit "/instruments/%5ETNX"
    open_chart_settings
    expect(page).to have_field("start_date").and have_no_field("display_currency")
  end

  it "uses the same units in the screener's results" do
    seed(:interest_rate, "^TNX", "USD", base: 4, high: 5.31, before_last: 4.98, last: 5.01)
    login_as(create(:user), scope: :user)
    visit screeners_path(indicator_kind: "rsi", period: 14, output: "value", comparator: "is_above", threshold: 1)

    expect(find(".screener-results tr", text: "^TNX")).to have_text("5.01%")
  end

  it "uses the same units in the list", :aggregate_failures do
    seed(:interest_rate, "^TNX", "USD", base: 4, high: 5.31, before_last: 5.04, last: 5.01)
    seed(:foreign_exchange, "EURUSD=X", "USD", base: 1.1965, high: 1.2018, before_last: 1.0669, last: 1.0681)
    visit "/instruments"
    prices = all(".asset-table-row").to_h { |row| [row.find(".instrument-name span:last-child").text, row.all(".asset-table-price, .asset-table-change").map { |cell| cell.text.squish }] }

    expect(prices.fetch("^TNX")).to match([start_with("5.01% "), "▼ -0.03 pt"])
    expect(prices.fetch("EURUSD=X")).to match([start_with("$1.0681 "), "▲ +0.11%"])
  end
end
