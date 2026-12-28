# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Sell in May" do
  # The change of the S&P 500 in each half from November 2022 on; the CAC 40 does the opposite.
  let(:changes) { [10, -5, 20, 10, 4] }

  before do
    seed_index("^GSPC", changes)
    seed_index("^FCHI", changes.map(&:-@))
  end

  # Flat within a half, and stopped on January 15, 2025, in the fifth.
  def seed_index(symbol, changes)
    levels = changes.reduce([100.0]) { |all, change| [*all, all.last * (1 + (change / 100.0))] }
    dates = (Date.new(2022, 10, 3)..Date.new(2025, 1, 15)).select(&:on_weekday?)
    seed_asset_values(create(:index, symbol: symbol), dates) do |date, _i|
      { close: levels[(((date.year - 2022) * 12) + date.month - 5) / 6] }
    end
  end

  def names = all("h2 a").map(&:text)
  def tables = all("table").map { |table| table.all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") } }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics and gives both halves of every year", :aggregate_failures do
      visit "/market-statistics"
      within("main") { click_link "Sell in May" }

      expect(names).to eq(["S&P 500", "CAC 40"])
      expect(page).to have_text("From November 2024 to April 2025: +4.0%, at the close of Jan 15, 2025.")
      expect(page).to have_text("would have missed a rise in 1 of 2 years, and avoided a fall in 1.", count: 2)
      expect(tables.first).to eq(["May to October | 1 of 2 | +2.5% | $10,450", "November to April | 2 of 2 | +15.0% | $13,200"])
      expect(tables.second).to eq(["2024 | +10.0% | +4.0%*", "2023 | −5.0% | +20.0%", "2022 | — | +10.0%"])
      expect(tables.third.last).to eq("November to April | 0 of 2 | −15.0% | €7,200")
      expect(page).to have_text("$10,000 kept in the index all year round, from the end of October 2022 to the end of October 2024, " \
                                "became $13,794.")
      expect(small_chart).to eq(
        label: "S&P 500: what $10,000 became, invested from November to April, from May to October and all year round",
        legend: ["Oct 2024", "November to April $13,200", "May to October $10,450", "All year round $13,794"],
        scale: ["$10,000"], names: %w[2023 2024],
        readings: [["Oct 31, 2022", "November to April $10,000", "May to October $10,000", "All year round $10,000"],
                   ["Apr 2023", "November to April $11,000", "May to October $10,000", "All year round $11,000"],
                   ["Oct 2023", "November to April $11,000", "May to October $9,500", "All year round $10,450"],
                   ["Apr 2024", "November to April $13,200", "May to October $9,500", "All year round $12,540"],
                   ["Oct 2024", "November to April $13,200", "May to October $10,450", "All year round $13,794"]]
      )
      expect(page).to have_link("log scale", href: "#log_scale").and have_css("p#log_scale", text: "logarithmic scale")
      expect(page).to have_text("* Up to the close of Jan 15, 2025.", count: 2)
      expect(page.text.index("on Saturdays")).to be < page.text.index("French companies pay")
      expect(page).to have_no_text("Over the last 20 years")
    end

    it "colours rises and falls", :aggregate_failures do
      visit "/sell-in-may"

      expect(page).to have_css("td.article-up", text: "+20.0%", exact_text: true)
      expect(page).to have_css("td.article-down", text: "−5.0%", exact_text: true)
    end

    it "puts the CAC 40 first in French", :aggregate_failures do
      visit "/fr/returns-by-month"
      click_link "Sell in May", match: :first

      expect(page).to have_current_path("/fr/sell-in-may")
      expect(names).to eq(["CAC 40", "S&P 500"])
      expect(page).to have_text("De novembre 2024 à avril 2025 : −4,0 %, à la clôture du 15 janvier 2025.", normalize_ws: true)
      expect(tables.first.first).to eq("Mai à octobre | 1 sur 2 | −2,5 % | 9 450 €")
    end

    it "shows only an index with both halves, and says so without any", :aggregate_failures do
      Asset.find_by(symbol: "^FCHI").asset_values.where(date: ...Date.new(2024, 3, 1)).delete_all
      visit "/sell-in-may"
      expect(names).to eq(["S&P 500"])

      Asset.find_by(symbol: "^GSPC").asset_values.delete_all
      visit "/sell-in-may"
      expect(page).to have_text("We don't have enough closing prices")
      expect(page).to have_no_table
    end
  end

  context "with more than 20 years" do
    before { driven_by(:rack_test) }

    # Every winter gains until 2000 and every summer gives it back; the last two winters fall and the summers recover.
    it "says how often each half rose, and over the last 20", :aggregate_failures do
      Asset.destroy_all
      months = (Date.new(1980, 4, 1)..Date.new(2002, 11, 30)).map(&:end_of_month).uniq
      winter_close = ->(date) { (date >> 2).year > 2000 ? 90 : 110 }
      seed_asset_values(create(:index, symbol: "^GSPC"), months) do |date, _i|
        { close: date.month.between?(5, 10) ? 100 : winter_close.call(date) }
      end
      visit "/sell-in-may"

      expect(page).to have_text("would have missed a rise in 2 of 23 years, and avoided a fall in 21.")
      expect(page).to have_text("Over the last 20 years, the index rose 2 times from May to October, and 18 times from November to April.")
    end
  end

  context "with a phone 320 px wide", :js do
    before { emulate_width(320) }
    after { clear_emulated_width }

    it "fits both tables in both languages", :aggregate_failures do
      %w[/sell-in-may /fr/sell-in-may].each do |path|
        visit path
        expect(page).to have_css(".period-table-container", count: 4)
        overflow = page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")
        expect(overflow).to all(eq(0))
      end
    end
  end
end
