# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Round-number milestones" do
  before do
    seed("^GSPC", "2024-01-02" => 950, "2024-01-22" => 1_020, "2024-02-12" => 980, "2024-03-04" => 1_500, "2024-04-01" => 2_010, "2024-04-22" => 2_100)
    seed("^NDX", "2024-01-02" => 4_900, "2024-01-22" => 5_100)
    seed("BTC-USD", "2024-01-02" => 9_000, "2024-01-22" => 10_500, "2024-02-12" => 21_000, "2024-03-04" => 12_500)
    seed("^FCHI", "2024-01-02" => 2_900, "2024-01-22" => 3_100, "2024-02-12" => 2_950, "2024-03-04" => 3_200)
  end

  def seed(symbol, closes)
    seed_asset_values(create(:index, symbol: symbol), closes.keys.map { |day| Date.parse(day) }) { |_date, i| { close: closes.values[i] } }
  end

  def names = all("h2 a").map(&:text)
  def tables = all("table").map { |table| table.all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") } }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics and dates each level of each market", :aggregate_failures do
      visit "/market-statistics"
      within("main") { click_link "Round-number milestones" }

      expect(names).to eq(["S&P 500", "Nasdaq 100", "Bitcoin", "CAC 40"])
      expect(page).to have_text("It has never closed above 3,000 points, 42.9% higher than its close of Apr 22, 2024.")
      expect(page).to have_text("It has never closed above $30,000, 140.0% higher than its close of Mar 4, 2024.")
      expect(tables).to eq([["2,000 | Apr 1, 2024 after 2 months | Never since", "1,000 | Jan 22, 2024 | Feb 12, 2024"],
                            ["5,000 | Jan 22, 2024 | Never since"],
                            ["$20,000 | Feb 12, 2024 after 21 days | Mar 4, 2024", "$10,000 | Jan 22, 2024 | Never since"],
                            ["3,000 | Jan 22, 2024 | Feb 12, 2024"]])
    end

    it "draws how long each level went back and forth, but not for a single level", :aggregate_failures do
      visit "/market-milestones"

      expect(page).to have_css("figure", text: "From the first close above each level to the last close below it", count: 2)
      spans = all("figure").map { |chart| chart.all(".milestone-span", visible: :all).map { |span| span[:style] } }
      expect(spans).to eq([["--start: 76.9%; --size: 0.0%", "--start: 0.0%; --size: 23.1%"],
                           ["--start: 50.0%; --size: 50.0%", "--start: 0.0%; --size: 0.0%"]])
    end

    it "draws nothing for levels all reached on the same day" do
      Asset.find_by(symbol: "^NDX").asset_values.find_by!(date: "2024-01-22").update!(close: 10_100)
      visit "/market-milestones"

      expect(tables.second.size).to eq(2)
      expect(page).to have_css("figure", count: 2)
    end

    it "never puts the next level 0.0% higher" do
      seed_asset_values(Asset.find_by(symbol: "^NDX"), [Date.new(2024, 2, 12)]) { { close: 9_998 } }
      visit "/market-milestones"

      expect(page).to have_text("0.02% higher than its close")
    end

    it "puts the CAC 40 first in French", :aggregate_failures do
      visit "/fr/market-milestones"

      expect(names).to eq(["CAC 40", "S&P 500", "Nasdaq 100", "Bitcoin"])
      expect(page).to have_text("Il n'a jamais clôturé au-dessus de 4 000 points, soit 25,0 % de plus que sa clôture du 4 mars 2024.", normalize_ws: true)
      expect(tables.last.first).to eq("20 000 $ | 12 févr. 2024 après 21 jours | 4 mars 2024")
    end

    it "explains itself before the first prices arrive" do
      Asset.destroy_all
      visit "/market-milestones"

      expect(page).to have_text("No closing prices yet.")
    end
  end

  context "on a screen 320 px wide", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "shows the whole tables, in both languages", :aggregate_failures do
      emulate_width(320)

      ["/market-milestones", "/fr/market-milestones"].each do |path|
        visit path

        expect(page).to have_css(".period-table-container", count: 4)
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
        expect(page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to all(eq(0)), path
      end
    end
  end
end
