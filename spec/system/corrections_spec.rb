# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Corrections" do
  # One close a month from the end of January 2001.
  def seed(symbol, *closes)
    dates = closes.each_index.map { |i| Date.new(2001, 1, 31) >> i }
    seed_asset_values(create(:index, symbol: symbol), dates) { |_date, i| { open: closes[i], close: closes[i] } }
  end

  def rows(caption)
    within("[aria-label='#{caption}']") { all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") } }
  end

  def section(name) = find("h2", text: name)
  def state(name) = section(name).first("~ [id^=study_now_]").all("p").first(2).map { |text| text.text.squish }.join(" ")
  def summary(name) = section(name).first("~ ul").all("li").map(&:text)

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the footer with the fall under way, what usually happens and each fall", :aggregate_failures do
      seed("^GSPC", 100, 80.5, 90, 100, 75, 80, *([95] * 24), 100, 88, 94)
      visit root_path
      within("footer") { click_link "Corrections" }

      expect(page).to have_current_path("/stock-market-corrections")
      expect(state("S&P 500")).to eq(
        "The latest fall of 10% isn't over. On Aug 31, 2003, the index closed 10% or more below its high of Jul 31, 2003 for the first time. " \
        "Its lowest close, on Aug 31, 2003, was −12.0% from that high. " \
        "The fall will be over with a close of 100.00 or more: back at that high, or 20% above its lowest close. " \
        "Since its high of Jul 31, 2003: −6.0%, at the close of Sep 30, 2003."
      )
      expect(summary("S&P 500")).to eq(
        ["Since 2001, the index has fallen 10% or more 3 times, about once every 11 months. Of the 2 falls that are over, 1 reached 20%.",
         "Counting from the high, half of the falls that stopped before 20% were back there in about 3 months, and half of those that reached 20% in about 2.3 years.",
         "One year after the first close 10% below the high, the index was higher in 2 of 2 cases. One year after any day, it was higher 24% of the time."]
      )
      expect(page).to have_css(".below-high-chart svg[aria-label$='Deepest: 25.0%, on May 31, 2001.']")
      expect(first(".small-chart-legend").text.strip).to eq("a fall of 10%")
      expect(rows("S&P 500: every fall of 10%")).to eq(
        ["Aug 31, 2003 high: Jul 31, 2003 | −12.0% Aug 31, 2003 | Not yet",
         "May 31, 2001 high: Apr 30, 2001 | −25.0% May 31, 2001 | 2.3 years Jul 31, 2003",
         "Feb 28, 2001 high: Jan 31, 2001 | −19.5% Feb 28, 2001 | 3 months Apr 30, 2001"]
      )
    end

    it "puts the CAC 40 first in French, and says that no fall is under way", :aggregate_failures do
      seed("^GSPC", 100, 85, 100)
      seed("^FCHI", 100, 85, 100, 110, 99.5)
      visit "/fr/articles/marche-haussier-vs-baissier"
      click_link "chaque baisse de 10\u00a0% des deux indices"

      expect(page).to have_current_path("/fr/stock-market-corrections")
      expect(all("h2 a").map(&:text)).to eq(["CAC 40", "S&P 500"])
      expect(state("CAC 40")).to eq("Aucune baisse de 10 % n'est en cours. Une nouvelle commencerait avec une clôture de 99,00 ou moins. Depuis son sommet du 30 avril 2001 : −9,5 %, à la clôture du 31 mai 2001.")
      expect(state("S&P 500")).to eq("Aucune baisse de 10 % n'est en cours. Une nouvelle commencerait avec une clôture de 90,00 ou moins. Sa clôture du 31 mars 2001 est la plus haute depuis la dernière de ces baisses.")
      expect(summary("CAC 40").size).to eq(1)
      expect(rows("CAC 40\u00a0: chaque baisse de 10\u00a0%")).to eq(["28 févr. 2001 sommet : 31 janv. 2001 | −15,0 % 28 févr. 2001 | 2 mois 31 mars 2001"])
    end

    it "never puts the index at 0.0% from its high" do
      seed("^GSPC", 100, 85, 100, 110, 109.97)
      visit "/stock-market-corrections"

      expect(state("S&P 500")).to end_with("Since its high of Apr 30, 2001: −0.03%, at the close of May 31, 2001.")
    end

    it "explains itself before the first prices arrive" do
      visit "/stock-market-corrections"

      expect(page).to have_text("No closing prices yet.").and have_no_css("table")
    end
  end

  context "on a 320 px screen", :js do
    before { accept_cookie_consent }

    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "shows whole tables", :aggregate_failures do
      seed("^FCHI", 100, 45, 55, *([90] * 30), 100)
      emulate_width(320)
      visit "/fr/stock-market-corrections"

      expect(page).to have_css("tbody tr", text: "2,7 ans")
      wide = "[...document.querySelectorAll('html, .period-table-container')].filter((e) => e.scrollWidth > e.clientWidth).length"
      expect(page.evaluate_script(wide)).to eq(0)
    end
  end
end
