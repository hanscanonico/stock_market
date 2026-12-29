# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Strategies tested on an asset" do
  before do
    driven_by(:rack_test)
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "AAPL", sides: { "2025-04-01" => "buy" })
    create(:arena_backtest, :example, example_key: "breakout", example_symbol: "AAPL")
  end

  it "ranks them on the asset's page and opens each test", :aggregate_failures do
    visit "/instruments/AAPL"

    within(".asset-strategy-tests") do
      expect(page).to have_css("h2", text: "Trading strategies tested on Apple")
      expect(page).to have_text("day by day from Mar 3, 2025 to Apr 30, 2025, trading costs included. 2 of the 2 beat simply holding.")
      expect(find("tr.arena-benchmark-row").text(normalize_ws: true)).to eq("Simply holding $105,000 -30.00%")
      expect(all("tr", text: "Golden cross").map { it.text(normalize_ws: true) }).to eq(["Golden cross $112,000 -20.00%"])
      expect(page).to have_css(".arena-rule-row", text: "Own Apple only while the 50-day average price is above the 200-day average.")
      expect(page).to have_link("Test your own rules on Apple").and have_link("See all 2 strategies", href: "/alpha-arena/strategies/aapl")
      expect(page).to have_no_css("details")
      click_link "Golden cross"
    end
    expect(page).to have_current_path("/alpha-arena/examples/golden-cross/aapl")
    expect(page).to have_text("At the close of Apr 30, 2025, this strategy was invested, after buying on Apr 1, 2025.")
  end

  it "speaks French, and stays away from an asset without tests", :aggregate_failures do
    visit "/fr/instruments/AAPL"
    expect(page).to have_css("h2", text: "Stratégies de trading testées sur Apple")
    expect(page).to have_link("Croix dorée", href: "/fr/alpha-arena/examples/golden-cross/aapl")
    expect(page).to have_text("Détenir Apple seulement tant que la moyenne à 50 jours dépasse la moyenne à 200 jours.")

    create(:stock, symbol: "IBM")
    visit "/instruments/IBM"
    expect(page).to have_no_css(".asset-strategy-tests")
  end

  context "with a stock of the weekly study" do
    before do
      create(:stock, symbol: "KO", name: "Coca-Cola")
      Arena::StockResult.strategies.each do |key|
        create(:arena_stock_result, example_key: key, final_value: key == "golden_cross" ? 90_000 : 150_000)
      end
    end

    it "opens on the best strategies beside simply holding, says what each does, and leads to the study", :aggregate_failures do
      visit "/instruments/KO"

      within(".asset-strategy-tests") do
        expect(page).to have_css("h2", text: "Trading strategies tested on Coca-Cola")
        expect(page).to have_text("from Dec 21, 2016 to Dec 21, 2026, trading costs included. " \
                                  "None of the 11 beat simply holding. Here are the 3 that did best.")
        expect(find("tr.arena-benchmark-row").text(normalize_ws: true)).to eq("Simply holding $200,000 -30.00%")
        expect(all("tbody th").size).to eq(4)
        expect(page).to have_css(".arena-rule-row", text: "KO", count: 3)
        expect(page).to have_link("See how the same strategies did on every US stock", href: "/alpha-arena/buy-and-hold")
      end
    end

    it "gives the others in one click", :aggregate_failures do
      visit "/instruments/KO"

      within(".asset-strategy-tests") do
        expect(page).to have_no_link("Golden cross")
        find("summary", text: "The 8 other strategies").click
        expect(page).to have_link("Golden cross", href: "/alpha-arena/examples/golden-cross")
        expect(all("tbody th").size).to eq(12)
      end
    end

    it "takes the stock to the visitor's own rules, if there are prices to test them on", :aggregate_failures do
      visit "/instruments/KO"
      expect(page).to have_css(".asset-strategy-tests").and have_no_link("Test your own rules on KO")

      seed_asset_values(Asset.find_by_symbol("KO"), [2.days.ago.to_date, Date.yesterday])
      visit "/instruments/KO"
      form = new_arena_backtest_path(template: "200_day_average", config: { symbols: ["KO"] })
      expect(page).to have_link("Test your own rules on KO", href: form).and have_link("Test a strategy on it", href: form)
    end

    it "speaks French" do
      visit "/fr/instruments/KO"

      expect(page).to have_link("Voir les résultats des mêmes stratégies sur toutes les actions américaines",
                                href: "/fr/alpha-arena/buy-and-hold")
    end
  end
end
