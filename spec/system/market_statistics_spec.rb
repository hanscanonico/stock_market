# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Market statistics" do
  include UnderTheNavbar

  def sections = all("main section").to_h { |section| [section.find("h2").text, section.all("li a").map(&:text)] }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the header and groups every page of figures", :aggregate_failures do
      visit "/support"
      within(".navbar") { click_link "Market stats" }

      expect(page).to have_current_path("/market-statistics")
      expect(page).to have_title(/\AStock Market Statistics: Returns, Records and Falls/)
      expect(sections.keys).to eq(["Rankings of stocks and funds", "Returns", "Months, days and seasons", "Central banks, elections and other events", "Falls", "Records, trends and daily moves"])
      expect(sections["Returns"].first).to eq("Markets today")
      expect(sections["Falls"]).to eq(["Bear markets", "Corrections", "Worst fall of each year", "When stocks fall"])
      expect(sections.values.sum(&:size)).to eq(MarketStatistics::PAGES.size)
      expect(page).to have_text("#{MarketStatistics::PAGES.size} pages of figures")
      expect(all(".contents-topic").pluck(:href)).to eq(all("main section").map { |section| "##{section[:id]}" })
    end

    it "leads to the French pages from the French footer", :aggregate_failures do
      visit "/fr/support"
      within("footer") { click_link "Toutes les statistiques" }

      expect(page).to have_current_path("/fr/market-statistics")
      expect(page).to have_text("Chaque baisse de 20 % ou plus, et ce qui a suivi.")
      expect(all("main li a").pluck(:href)).to all(start_with("/fr/"))
      within("main") { click_link "Marchés baissiers" }
      expect(page).to have_current_path("/fr/bear-markets")
    end

    it "draws a page of each group, and opens it from the drawing", :aggregate_failures do
      seed_steady_closes(create(:index, symbol: "^GSPC"), Date.new(2019, 12, 2)..Date.new(2022, 1, 7), "2020-04-01" => 1.1, "2020-09-01" => 0.7, "2021-01-04" => 1.5)
      visit "/market-statistics"

      expect(all("main section").map { |section| section.all(".contents-picture").size }).to eq([0, 1, 1, 1, 1, 1])
      expect(find("#calendar .contents-picture").text.squish).to eq("S&P 500: average change of each month Best: January, +25.0%")
      expect(find("#calendar .column-chart-above")["d"]).to eq("M1.26,0.0h5.83V62.5h-5.83zM26.26,50.0h5.83V62.5h-5.83z")
      click_link "S&P 500: how far below its last high"
      expect(page).to have_current_path("/bear-markets")
    end

    it "stays marked in the header on each page of figures, and on no other", :aggregate_failures do
      %w[/market-statistics /fr/bear-markets /cac-40-stocks].each do |path|
        visit path
        expect(page).to have_css(".navbar-link.active", text: /\A(Market stats|Bourse en chiffres)/, count: 1)
      end
      %w[/articles /fr /stock-alerts].each do |path|
        visit path
        expect(page).to have_no_css(".navbar-link.active", text: /\A(Market stats|Bourse en chiffres)/)
      end
    end
  end

  context "on a screen 320 px wide", :js do
    after { clear_emulated_width }

    it "fits the page and jumps to a group", :aggregate_failures do
      emulate_width(320)
      %w[/fr/market-statistics /market-statistics].each do |path|
        visit path
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
      end
      within("main") { click_link "Falls" }
      expect(space_under_the_bar("document.querySelector('#falls')")).to be_between(0, 100)
    end

    it "opens a page from anywhere on its entry" do
      emulate_width(320)
      visit "/market-statistics"

      touched = find("#falls li:first-child p").evaluate_script(<<~JS)
        (({ left, top, width, height }) => document.elementFromPoint(left + width / 2, top + height / 2).getAttribute("href"))(
          (this.scrollIntoView({ block: "center", behavior: "instant" }), this.getBoundingClientRect()))
      JS
      expect(touched).to eq("/bear-markets")
    end
  end
end
