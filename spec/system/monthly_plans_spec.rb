# frozen_string_literal: true

require "rails_helper"

RSpec.describe "What $100 a month became" do
  let(:first_month) { Date.new(2010, 1, 1) }

  before do
    seed_index("^SP500TR", "2019-12-31" => 90, "2020-01-31" => 120, "2020-02-29" => 110, "2020-03-02" => 150)
    seed_index("^FCHI", "2019-12-31" => 80, "2020-01-31" => 85, "2020-02-29" => 90, "2020-03-02" => 50)
  end

  # Purchases cost 100 on the first of each month, up to March 2020, unless a close is given.
  def seed_index(symbol, closes)
    months = (first_month..Date.new(2020, 2, 29)).map(&:beginning_of_month).uniq
    dates = [*months.flat_map { |month| [month, month.end_of_month] }, Date.new(2020, 3, 2)]
    seed_asset_values(create(:index, symbol: symbol), dates) { |date, _i| { close: closes.fetch(date.to_s, 100) } }
  end

  def names = all("h2 a").map(&:text)
  def tables = all("table").map { |table| table.all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") } }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics and gives every finished plan and every starting year", :aggregate_failures do
      visit "/market-statistics"
      within("main") { click_link "What $100 a month became" }

      expect(names).to eq(["S&P 500", "CAC 40"])
      expect(page).to have_text("$100 a month for 10 years is $12,000 paid in. One such plan starts every month. " \
                                "Of the 3 that have finished, as many ended above $13,200 as below it, and 1 ended with less than was paid in. " \
                                "The worst, from January 2010 to December 2019, ended at $10,800.")
      expect(tables.first).to eq(["Worst | $10,800 2010–2019", "Middle | $13,200", "Best | $14,400 2010–2020",
                                  "Ended at a loss | 1 of 3"])
      expect(tables.second.first).to eq("2020 | $300 | $400 | +33%")
      expect(tables.second.last).to eq("2010 | $12,300 | $18,400 | +50%")
      expect(tables.third.last).to eq("Ended at a loss | 3 of 3")
      expect(tables.fourth.first).to eq("2020 | €300 | €200 | −33%")
      expect(page).to have_css("td.article-up", text: "+33%").and have_css("td.article-down", text: "−33%")
      expect(page.text.index("Dividends reinvested. Up to")).to be < page.text.index("Without dividends. Up to")
    end

    it "draws what each starting year became, with what was paid in marked across it", :aggregate_failures do
      visit "/monthly-investing-results"

      expect(small_chart).to include(label: "S&P 500: what $100 a month has become, by the year it started", legend: ["Worth", "Paid in"])
      expect(small_chart[:readings].flatten.values_at(0, -1)).to eq(["2010 · Worth $18,400 · Paid in $12,300", "2020 · Worth $400 · Paid in $300"])
      expect(small_chart[:names].compact_blank).to eq(%w[2010 2015 2020])
      expect(small_chart[:scale]).to include("$0", "$10K")
      expect(small_chart(1)[:readings].flatten.last).to eq("2020 · Worth €200 · Paid in €300")
    end

    it "puts the CAC 40 first in French, and opens from the guide", :aggregate_failures do
      visit "/fr/articles/strategie-dca-investissement-programme"
      click_link "ce que 100 € par mois sont devenus"

      expect(page).to have_current_path("/fr/monthly-investing-results")
      expect(names).to eq(["CAC 40", "S&P 500"])
      expect(page).to have_text("Sur les 3 déjà terminés, autant ont fini au-dessus de 10 200 € qu'en dessous, et 3 ont fini sous la somme versée. Le pire, de janvier 2010 à décembre 2019, a fini à 9 600 €.", normalize_ws: true)
      expect(small_chart[:label].gsub(/[[:space:]]/, " ")).to eq("CAC 40 : ce que sont devenus 100 € par mois, selon l'année de départ")
      expect(small_chart[:readings].flatten.last.gsub(/[[:space:]]/, " ")).to eq("2020 · Valeur 200 € · Versé 300 €")
      expect(small_chart[:scale].map { it.gsub(/[[:space:]]/, " ") }).to include("0 €", "10 k €")
      expect(tables.first.first).to eq("Au pire | 9 600 € 2010–2019")
    end

    it "shows only an index with ten years of prices, and says so without any", :aggregate_failures do
      Asset.find_by(symbol: "^FCHI").asset_values.where(date: ...Date.new(2012, 1, 1)).delete_all
      visit "/monthly-investing-results"
      expect(names).to eq(["S&P 500"])

      Asset.find_by(symbol: "^SP500TR").asset_values.delete_all
      visit "/monthly-investing-results"
      expect(page).to have_text("We don't have ten years of closing prices to show yet.")
      expect(page).to have_no_table
    end
  end

  context "with thirty years of prices on a phone 320 px wide", :js do
    let(:first_month) { Date.new(1989, 1, 1) }

    before { emulate_width(320) }
    after { clear_emulated_width }

    it "sums up the ten-year plans and fits its tables in both languages", :aggregate_failures do
      { "/monthly-investing-results" => "a month for 10 years is", "/fr/monthly-investing-results" => /par mois pendant 10\sans/ }.each do |path, headline|
        visit path
        expect(page).to have_css("strong", text: headline, count: 2)
        expect(page).to have_css(".period-table-container", count: 4).and have_css("thead th", text: "36", count: 2)
        overflow = page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")
        expect(overflow).to all(eq(0))
      end
    end
  end
end
