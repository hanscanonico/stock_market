# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Market statistics" do
  def sections = all("main section").to_h { |section| [section.find("h2").text, section.all("li a").map(&:text)] }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the header and groups every page of figures", :aggregate_failures do
      visit "/support"
      within(".navbar") { click_link "Statistics" }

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

    it "stays marked in the header on each page of figures, and on no other", :aggregate_failures do
      %w[/market-statistics /fr/bear-markets /cac-40-stocks].each do |path|
        visit path
        expect(page).to have_css(".navbar-link.active", text: /\AStatisti/, count: 1)
      end
      %w[/articles /fr /stock-alerts].each do |path|
        visit path
        expect(page).to have_no_css(".navbar-link.active", text: /\AStatisti/)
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
      expect(page.evaluate_script("document.querySelector('#falls').getBoundingClientRect().top")).to be_between(0, 200)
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
