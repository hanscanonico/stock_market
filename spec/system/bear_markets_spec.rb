# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Bear markets" do
  before do
    seed_index("^GSPC", Date.new(1999, 1, 29), 100.0, 75.0, 95.0, 70.0)
    seed_index("^FCHI", Date.new(2001, 1, 31), 100.0, 80.0, 72.0)
  end

  def seed_index(symbol, from, high, fall, later, *last)
    closes = [high] + ([fall] * 6) + ([later] * 12) + last
    seed_asset_values(create(:index, symbol: symbol), closes.each_index.map { |i| from >> i }) { |_date, i| { open: closes[i], close: closes[i] } }
  end

  def names = all("h2 a").map(&:text)
  def rows = all("tbody tr, tfoot tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the footer and lists each fall with what came next, newest first", :aggregate_failures do
      visit root_path
      within("footer") { click_link "Bear markets" }

      expect(names).to eq(["S&P 500", "CAC 40"])
      expect(rows.first(4)).to eq(["Aug 29, 2000 | −26.3% Aug 29, 2000 as of Aug 29, 2000 | — | — | —", "Feb 28, 1999 | −25.0% Feb 28, 1999 | 0.0% | +26.7% | —", "Higher |  | 0 of 1 | 1 of 1 | 0 of 0", "After any day |  | 36% | 75% | —"])
      expect(page).to have_text("One year after the single bear market we can measure began, the S&P 500 was higher in 1 of 1 case.")
    end

    it "puts the CAC 40 first in French", :aggregate_failures do
      visit "/fr/bear-markets"

      expect(names).to eq(["CAC 40", "S&P 500"])
      expect(rows.first).to eq("28 févr. 2001 | −28,0 % 31 août 2001 au 31 juil. 2002 | 0,0 % | −10,0 % | —")
      expect(page).to have_text("Clôtures de janvier 2001 au 31 juillet 2002.")
    end

    it "opens from the guides on the CAC 40 and on bear markets", :aggregate_failures do
      { "performance-cac-40-historique" => "marchés baissiers du CAC 40",
        "marche-haussier-vs-baissier" => "chaque baisse de 20\u00a0% du S&P 500 et du CAC 40, et ce qui a suivi" }.each do |slug, link|
        visit "/fr/articles/#{slug}"
        click_link link
        expect(page).to have_current_path("/fr/bear-markets")
      end
    end
  end

  it "explains itself before the first prices arrive" do
    driven_by(:rack_test)
    Asset.destroy_all
    visit "/bear-markets"

    expect(page).to have_text("No closing prices yet.")
  end

  it "draws the falls that the table counts, and says them month by month", :aggregate_failures, :js do
    accept_cookie_consent
    visit "/bear-markets"

    within(first(".below-high-chart")) do
      slider = find(".chart-reader-slider", visible: :all)
      expect(find("svg")["aria-label"]).to eq("S&P 500: how far below its last high, month by month. Deepest: 26.3%, on Aug 29, 2000.")
      expect(find(".small-chart-legend").text).to eq("a fall of 20%")
      expect(find(".small-chart-scale").text.split).to eq(%w[−20% −10% 0%])
      slider.send_keys(:home)
      expect(page).to have_css(".chart-reading", text: "Jan 29, 1999 · at a high")
      slider.send_keys(:right)
      expect(page).to have_css(".chart-reading", text: "Feb 28, 1999 · 25.0% below the high")
    end
  end

  context "on a screen 320 px wide", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "fits the page and scrolls the table inside its frame", :aggregate_failures do
      emulate_width(320)
      visit "/fr/bear-markets"

      expect(page).to have_css("tbody tr", count: 3)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
      expect(page.evaluate_script("(e => e.scrollWidth > e.clientWidth)(document.querySelector('.period-table-container'))")).to be(true)
    end

    it "keeps the height of a chart while it is read" do
      accept_cookie_consent
      emulate_width(320)
      visit "/fr/bear-markets"
      page.execute_script("document.documentElement.style.fontSize = '150%'")
      height = -> { first(".below-high-chart").native.size.height }
      before = height.call
      first(".chart-reader-slider", visible: :all).send_keys(:left)

      expect(page).to have_css(".chart-reading", text: "30 juin 2002 · 28,0 % sous le sommet")
      expect(height.call).to eq(before)
    end
  end
end
