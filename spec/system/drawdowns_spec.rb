# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Large falls of a stock" do
  include ActiveSupport::Testing::TimeHelpers

  # A fall of 40% from the first close, one of 29%, one of exactly 30%, then one of 50% that isn't over.
  let(:closes) { [100, 60, 80, 100, 71, 120, 84, 130, 120, 200, 110, 100, 150] }
  let(:market_closes) { [5000, 4500, 4600, 5000, 5000, 5000, 5100, 5000, 5000, 6000, 5000, 4800, 5500] }
  let(:dates) { closes.each_index.map { |i| Date.new(2020, 1, 15) >> (i * 5) } }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2025, 1, 16, 9))
    # Closes this far apart would pass for holes in the history.
    stub_const("ArticleDataQueries::DATA_GAP_DAYS", 200)
    seed(create(:stock, symbol: "TSLA"), closes)
    seed(create(:index, symbol: "^GSPC"), market_closes)
  end

  def seed(asset, closes)
    seed_asset_values(asset, dates.first(closes.size)) { |_date, i| { close: closes[i] } }
    asset.refresh_price_cache!
  end

  def rows = find("table").all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish } }
  def summary = find_by_id("drawdowns_summary").text

  it "opens from the corrections of the indexes with each fall, the market's and the way back", :aggregate_failures do
    visit "/stock-market-corrections"
    click_link "Tesla"

    expect(page).to have_current_path("/drawdowns/TSLA")
    expect(page).to have_css("h1", text: "Tesla stock: every fall of 30%, and how long it took to recover")
    expect(page).to have_title("Tesla Stock: Every 30% Drop Since 2020 and Time to Recover")
    expect(page).to have_css("link[rel=canonical][href$='/drawdowns/TSLA']", visible: :all)
    expect(page).to have_text("From Jan 15, 2020 to Jan 15, 2025.")
    expect(page).to have_css("[id^=index_now_]", text: "25.0% below the record close of Oct 15, 2023")
    expect(summary).to eq(
      "Since 2020, Tesla stock has fallen 3 times to a close 30% or more below its record. " \
      "The latest of these falls isn't over: its lowest close so far, on Aug 15, 2024, was 50.0% below the record of Oct 15, 2023. " \
      "Of the 2 that are over, the quickest took 10 months to get back to its record, and the slowest 15 months."
    )
    expect(page).to have_css(".below-high-chart svg[aria-label='Tesla: how far below its record, month by month. Deepest: 50.0%, on Aug 15, 2024.']")
    expect(find(".small-chart-legend").text.strip).to eq("a fall of 30%")
    expect(rows).to eq([["Oct 15, 2023", "−50.0% Aug 15, 2024", "−20.0%", "Not yet"],
                        ["Feb 15, 2022", "−30.0% Jul 15, 2022", "+2.0%", "10 months Dec 15, 2022"],
                        ["Jan 15, 2020", "−40.0% Jun 15, 2020", "−10.0%", "15 months Apr 15, 2021"]])
    expect(page).to have_text("Our prices start on its first day on the market, Jan 15, 2020.").and have_no_text("isn't counted")
  end

  it "leads to the other stocks, the days of this one and its chart", :aggregate_failures do
    visit "/drawdowns/TSLA"

    expect(page).to have_link("Apple", href: "/drawdowns/AAPL").and have_no_link("Tesla", exact: true)
    expect(page).to have_link("← Corrections of the indexes", href: "/stock-market-corrections")
    expect(page).to have_text("Many stocks that fell this far never came back")
    expect(page).to have_link("Tesla (TSLA): price and chart", href: "/instruments/TSLA")
    click_link "Tesla stock: its biggest one-day drops and gains"
    click_link "Tesla stock: every fall of 30%, and how long it took to recover"
    expect(page).to have_current_path("/drawdowns/TSLA")
  end

  it "opens from the page of the stock" do
    visit "/instruments/TSLA"
    within("[aria-labelledby=asset-guides-title]") { click_link "Tesla stock: every fall of 30%, and how long it took to recover" }

    expect(page).to have_current_path("/drawdowns/TSLA")
  end

  it "leaves out, in French, a fall that may have begun before our prices", :aggregate_failures do
    seed(create(:stock, symbol: "MC.PA", currency: "EUR"), closes.first(9))
    seed(create(:index, symbol: "^FCHI"), market_closes)
    visit "/fr/drawdowns/MC.PA"

    expect(page).to have_css("h1", text: /\AAction LVMH.: chaque chute de 30.%, et le temps pour remonter\z/)
    expect(page).to have_css("th", text: "CAC 40")
    expect(summary).to match(/\ADepuis 2020, l'action LVMH a clôturé une fois 30.% ou plus sous son record\. Celle qui est terminée a mis 10 mois à s'effacer\.\z/)
    expect(rows).to match([["15 févr. 2022", /\A−30,0.% 15 juil\. 2022\z/, /\A\+2,0.%\z/, "10 mois 15 déc. 2022"]])
    expect(find(".below-high-chart svg")["aria-label"]).to match(/ Au plus bas.: 30,0.%, le 15 juillet 2022\.\z/)
    expect(page).to have_text(/Une chute n'est pas comptée.*le 15 janvier 2020, l'action a perdu jusqu'à 40,0.% et n'est revenue à ce prix que le 15 avril 2021\./)
    expect(page).to have_text("Beaucoup d'actions tombées aussi bas ne sont jamais remontées")
    trail = page.all("script[type='application/ld+json']", visible: :all).map { |script| JSON.parse(script.text(:all)) }
                .find { |schema| schema["@type"] == "BreadcrumbList" }["itemListElement"]
    expect(trail.map { |step| step.values_at("name", "item") }).to match(
      [["VantageLedger", "https://vantage-ledger.com/fr"], ["Corrections des indices", "https://vantage-ledger.com/fr/stock-market-corrections"],
       [/\AAction LVMH/, nil]]
    )
    expect(page).to have_text("Cette page commence le 15 janvier 2020, car les cours d'avant ce jour manquent")
  end

  it "puts a dash where the market has no close on one of the two days" do
    Asset.find_by_symbol("^GSPC").asset_values.find_by!(date: Date.new(2024, 8, 15)).destroy!
    visit "/drawdowns/TSLA"

    expect(rows.first).to eq(["Oct 15, 2023", "−50.0% Aug 15, 2024", "—", "Not yet"])
  end

  it "says nothing of the way back while the only fall isn't over" do
    seed(create(:stock, symbol: "HOOD"), [100, 200, 90])
    visit "/drawdowns/HOOD"

    expect(summary).to eq("Since 2020, Robinhood stock has closed 30% or more below its record once. " \
                          "The latest of these falls isn't over: its lowest close so far, on Nov 15, 2020, was 55.0% below the record of Jun 15, 2020.")
  end
end
