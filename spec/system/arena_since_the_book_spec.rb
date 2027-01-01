# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Famous strategies before and since their book" do
  before do
    store_book_tests({ "ninety_ten" => { since: 10.2 } }, from: Date.new(2004, 6, 30))
  end

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from a strategy's own page and goes back to it", :aggregate_failures do
      create(:arena_backtest, :classic, example_key: "all_weather")
      visit "/alpha-arena/portfolios/all-weather"
      click_link "Famous strategies before and since their book"

      expect(page).to have_current_path("/alpha-arena/since-the-book")
      expect(page).to have_text("none of these 7 famous strategies has done better than the S&P 500, and 1 about as well.")
      expect(small_chart(4)[:label]).to start_with("All-weather portfolio against the S&P 500 from June 2004:")
      within("#all_weather") { click_link "All-weather portfolio" }
      expect(page).to have_current_path("/alpha-arena/portfolios/all-weather")
    end

    it "reads in French" do
      visit "/fr/alpha-arena/since-the-book"

      expect(page).to have_css("h1", text: "Des stratégies célèbres, avant et après leur livre")
    end
  end

  context "on a phone", :js do
    before { driven_by(:selenium_chrome_headless) }

    after { clear_emulated_width }

    it "fits every column at 390 and 320 pixels, in both languages", :aggregate_failures do
      [[390, "/alpha-arena/since-the-book"], [320, "/fr/alpha-arena/since-the-book"]].each do |width, path|
        emulate_width(width)
        visit path
        expect(page).to have_css("#since_the_book_table")
        # Not every browser has the dictionary that splits "Portefeuille".
        page.execute_script("document.head.append(Object.assign(document.createElement('style'), { textContent: '* { hyphens: manual !important }' }))")
        expect(page_overflow).to eq(0)
        expect(page.evaluate_script("[...document.querySelectorAll('.book-table, .book-parts')].map(e => e.scrollWidth - e.clientWidth)"))
          .to all(be <= 0)
      end
    end
  end
end
