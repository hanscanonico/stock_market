# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A year in numbers, at the top of its markets page" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 1, 6, 9))
    create(:asset_sync_run, :completed, category: "stock", finished_at: Time.utc(2026, 1, 6, 4))
    create(:stock, symbol: "KO", current_price: 80, current_price_date: Date.new(2026, 1, 5))
    seed_sp500
    seed_closes(:index, "^SP500TR", 90.0, 100.0, 105.0, 113.0, 100.0, 101.0, 112.0, 124.0, 115.0)
    seed_closes(:commodity, "CL=F", 55.0, 60.0, 61.0, 50.0, 55.0, 70.0, 66.0, 90.0, 91.0)
    seed_closes(:crypto, "BTC-USD", 80_000.0, 90_000.0, 91_000.0, 92_000.0, 60_000.0, 61_000.0, 62_000.0, 45_000.0, 46_000.0)
  end

  # The last closes of 2023 and 2024, six sessions of 2025, its last on Dec 31, and one of 2026.
  def seed_closes(factory, symbol, *closes)
    dates = [Date.new(2023, 12, 29), Date.new(2024, 12, 31), Date.new(2025, 2, 3), Date.new(2025, 3, 3), Date.new(2025, 4, 7), Date.new(2025, 4, 8),
             Date.new(2025, 9, 2), Date.new(2025, 12, 31), Date.new(2026, 1, 5)]
    seed_asset_values(create(factory, symbol: symbol), dates) { |_date, i| { open: closes[i], close: closes[i] } }
  end

  # Flat at 100 from October 2023, then a close that moves on each of these days and stays there.
  def seed_sp500
    moves = { "2025-02-03" => 104, "2025-03-03" => 112, "2025-04-07" => 98, "2025-04-08" => 99, "2025-09-02" => 109,
              "2025-12-31" => 120, "2026-01-05" => 110 }.transform_keys { Date.iso8601(it) }
    days = (Date.new(2023, 10, 2)..Date.new(2026, 1, 5)).reject { it.saturday? || it.sunday? }
    seed_asset_values(create(:index, symbol: "^GSPC"), days) do |day, _i|
      close = moves.select { |date, _| date <= day }.values.last || 100.0
      { open: close, close: close }
    end
  end

  def numbers = all("#year_numbers li").map { it.text.squish }

  it "tells a finished year in figures, each leading to the page it comes from", :aggregate_failures do
    visit "/markets/2025"

    within("#year_numbers") do
      expect(page).to have_css("h2", text: "2025 in numbers")
      expect(page).to have_text("The S&P 500 unless another market is named, to the New York close of December 31, 2025.")
      expect(page).to have_text("Wall Street forecasts the index without them")
    end
    expect(numbers).to eq([
      "S&P 500, with dividends +24.0% Average year 2024–2025, from the first full year of the index with dividends: +17.6%",
      "Record closes 3 Average year 2025: 3",
      "Deepest fall −12.5% From the close of Mar 3 to that of Apr 7 In half the years 2024–2025, the deepest fall reached 6.3% or more",
      "Best day +10.1% Sep 2", "Worst day −12.5% Apr 7",
      "Days that closed 1% or more up or down 6 Average year 2024–2025: 3",
      "Best and worst market Crude oil +50.0% Bitcoin −50.0%",
      "Wall Street's forecast Banks' average forecast +6,514.0% S&P 500, without dividends +20.0%"
    ])
    expect(page).to have_link("Record closes", href: "/record-highs")
    expect(page).to have_link("Best day", href: "/markets/2025/09/02")
    expect(page).to have_link("S&P 500, with dividends", href: "/instruments/%5ESP500TR#asset-years-title")
    expect(page).to have_link("Best and worst market", href: "#ranked_markets")
    expect(page).to have_no_css("#year_number_claude")
  end

  it "shares a finished year with its picture, and a year without one with the site's", :aggregate_failures do
    visit "/fr/markets/2025"
    expect(page).to have_css("meta[property='og:image'][content*='/share/year_2025-fr.png?v=']", visible: :all)
    expect(page).to have_css("meta[property='og:image:alt'][content^='2025 en chiffres']", visible: :all)

    stub_const("SeoHelper::SHARE_CARD_PATHS", SeoHelper::SHARE_CARD_PATHS.except("year_2025-fr"))
    visit "/fr/markets/2025"
    expect(page).to have_css("meta[property='og:image'][content*='/share/site-fr.png?v=']", visible: :all)
    expect(page).to have_no_css("meta[property='og:image:alt'][content^='2025 en chiffres']", visible: :all)
  end

  it "says the same in French" do
    visit "/fr/markets/2025"

    within("#year_numbers") do
      expect(page).to have_css("h2", text: "2025 en chiffres")
      expect(page).to have_css("li", text: /Meilleure séance[[:space:]]+\+10,1[[:space:]]%[[:space:]]+2[[:space:]]septembre/)
      expect(page).to have_link("Clôtures record", href: "/fr/record-highs")
    end
  end

  it "leaves the year under way out in January, and the months and quarters always" do
    visit "/markets/2026"
    expect(page).to have_css("h1", text: "How markets have done in 2026 so far").and have_no_css("#year_numbers")

    visit "/markets/2025/12"
    expect(page).to have_no_css("#year_numbers")
    visit "/markets/2025/q4"
    expect(page).to have_no_css("#year_numbers")
  end

  context "with a phone", :js do
    before do
      driven_by(:selenium_chrome_headless)
      accept_cookie_consent
    end

    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "puts each figure beside its title, all ending on the same line", :aggregate_failures do
      emulate_width(390)
      visit "/markets/2025"

      figures = page.evaluate_script(<<~JS)
        [...document.querySelectorAll(".year-number-figure .mono")].map((figure) => Math.round(figure.getBoundingClientRect().right))
      JS
      expect(figures.uniq.size).to eq(1)
      title, figure = ["a", ".mono"].map { |css| find_by_id("year_number_records").find(css).native.rect }
      expect(figure.y).to be < title.y + title.height
    end
  end
end
