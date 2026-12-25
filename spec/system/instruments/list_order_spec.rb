# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Sorting the instrument list by daily change" do
  before do
    { "AAA" => 1.5, "BBB" => -4, "CCC" => 7 }.each { |symbol, change| priced(:stock, symbol, change) }
    priced(:etf, "FUND", 9)
  end

  def priced(type, symbol, change, price: 50, date: Date.new(2026, 12, 21))
    create(type, symbol: symbol, name: "#{symbol} name", currency: "USD", current_price: price, current_price_date: date,
                 daily_change_percent: change)
  end

  def click_sort(title) = click_link(title)
  def symbols = all(".asset-table-symbol .row-link").map(&:text)

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "shows the largest rises first, then the largest falls, within the category", :aggregate_failures do
      visit "/instruments?category=stock"
      expect(symbols).to eq(%w[AAA BBB CCC])

      click_sort "Daily change, largest rises first"
      expect(symbols).to eq(%w[CCC AAA BBB])
      expect(page).to have_css("th[aria-sort='descending']", text: "Daily change")

      click_sort "Daily change, largest falls first"
      expect(symbols).to eq(%w[BBB AAA CCC])
      expect(page).to have_css("th[aria-sort='ascending']", text: "Daily change")

      click_sort "Symbol, alphabetical order"
      expect(symbols).to eq(%w[AAA BBB CCC])
    end

    it "puts last what didn't move in the latest session: older prices, unknown changes and stocks under a dollar", :aggregate_failures do
      priced(:stock, "OLD", 80, date: Date.new(2026, 12, 18))
      priced(:stock, "PENNY", 66, price: 0.02)
      priced(:stock, "EARLY.PA", 10, date: Date.new(2026, 12, 22))
      priced(:stock, "CHEAP.PA", 11, price: 0.5).update!(currency: "EUR")
      priced(:stock, "NEW", nil, price: nil, date: nil)
      priced(:crypto, "DOGE-USD", 12, price: 0.02)
      visit "/instruments?sort=rises"

      expect(symbols).to eq(%w[DOGE-USD CHEAP.PA EARLY.PA FUND CCC AAA BBB OLD PENNY NEW])
      expect(page).to have_text("Stocks under $1, assets without a price for the latest session and unknown changes come last.")
    end

    it "compares each asset with the latest session of its own category" do
      priced(:crypto, "BTC-USD", 20, date: Date.new(2026, 12, 25))
      priced(:etf, "LATE", 30, date: Date.new(2026, 12, 18))
      priced(:etf, "OTHER", 2)
      visit "/instruments?sort=rises"

      expect(symbols).to eq(%w[BTC-USD FUND CCC OTHER AAA BBB LATE])
    end

    it "takes the newest date where a category is split between two sessions" do
      priced(:crypto, "LATE-USD", 30, date: Date.new(2026, 12, 20))
      priced(:crypto, "BTC-USD", 1)
      visit "/instruments?category=crypto&sort=rises"

      expect(symbols).to eq(%w[BTC-USD LATE-USD])
    end

    it "sorts rates on the points they show", :aggregate_failures do
      { "SHORT" => [1, 1.03], "LONG" => [4, 4.05], "FALLING" => [2, 1.99] }.each do |symbol, closes|
        rate = create(:interest_rate, symbol: symbol)
        [Date.new(2026, 12, 18), Date.new(2026, 12, 21)].zip(closes) do |date, close|
          create(:stock_value, asset: rate, date: date, close: close, low: 0)
        end
      end
      visit "/instruments?category=interest_rate&sort=rises"
      expect(all(".asset-table-change").map { |cell| cell.text.squish }).to eq(["▲ +0.05 pt", "▲ +0.03 pt", "▼ -0.01 pt"])

      visit "/instruments?sort=rises"
      expect(symbols).to eq(%w[FUND CCC AAA LONG SHORT FALLING BBB])
      visit "/instruments?sort=falls"
      expect(symbols).to eq(%w[BBB FALLING SHORT LONG AAA CCC FUND])
    end

    it "keeps the order on the ways out of a search", :aggregate_failures do
      ["Clear", "Show all assets"].each do |way_out|
        visit "/instruments?category=stock&sort=rises&search=AAA"
        click_link way_out
        expect(symbols).to eq(%w[CCC AAA BBB])
      end
      visit "/instruments?category=stock&sort=rises&search=zzzz"
      within(".empty-state") { click_link "Show all assets" }
      expect(symbols).to eq(%w[FUND CCC AAA BBB])
    end

    it "keeps the order in the other categories, the next page and a search", :aggregate_failures do
      26.times { |index| priced(:stock, format("S%02d", index), -5 - index) }
      visit "/fr/instruments?sort=falls"
      expect(symbols.first).to eq("S25")

      click_link "2"
      expect(symbols.last).to eq("FUND")
      expect(page).to have_css(".pagy-items-form input[name='sort'][value='falls']", visible: :all)
      click_link "ETFs"
      expect(page).to have_css("th[aria-sort='ascending']", text: "Variation du jour")
      fill_in "search", with: "name"
      click_button "Rechercher"
      expect(page).to have_css("th[aria-sort='ascending']")
    end

    it "keeps sorted lists out of search engines and ignores an unknown order", :aggregate_failures do
      visit "/instruments?sort=rises"
      expect(page).to have_css("meta[name='robots'][content*='noindex']", visible: :all)

      visit "/instruments?sort=price"
      expect(symbols).to eq(%w[AAA BBB CCC FUND])
      expect(page).to have_no_css("meta[name='robots'][content*='noindex']", visible: :all)
    end
  end

  context "with JavaScript", :js do
    def search_for(text)
      fill_in "search", with: text
      click_button "Search"
      expect(page).to have_css(".search-results-header", text: text)
    end

    it "opens the sorted list from the home page, under its own title", :aggregate_failures do
      visit "/"
      click_sort "Daily change, largest rises first"

      expect(page).to have_css("tbody tr:first-child", text: "FUND").and have_no_css(".home-hero")
      expect(page).to have_current_path("/instruments?category=all&sort=rises")
      expect(page).to have_title(I18n.t("seo.instruments.title"))
    end

    it "keeps the order and the address through a category, a search and the way back", :aggregate_failures do
      visit "/instruments?sort=rises"
      click_link "Stocks"
      expect(page).to have_css("tbody tr:first-child", text: "CCC")
      expect(page).to have_current_path("/instruments?category=stock&sort=rises")

      search_for "name"
      expect(page).to have_css("tbody tr", count: 3).and have_css("tbody tr:first-child", text: "CCC")
      expect(page).to have_current_path("/instruments?category=stock&sort=rises&search=name")

      page.go_back
      expect(page).to have_current_path("/instruments?category=stock&sort=rises")
    end

    it "keeps one title from the first page of the list to a sorted search", :aggregate_failures do
      visit "/instruments"
      expect(page).to have_title(I18n.t("seo.instruments.title"))

      click_sort "Daily change, largest rises first"
      expect(page).to have_css("th[aria-sort='descending']")
      expect(page).to have_title(I18n.t("seo.instruments.title"))
    end

    it "leaves the keyboard focus where it was", :aggregate_failures do
      visit "/instruments"
      fill_in("search", with: "name").send_keys(:enter)
      expect(page).to have_css(".search-results-header").and have_field("search", with: "name", focused: true)
      page.active_element.send_keys("s")
      expect(page).to have_field("search", with: "names")

      { "Daily change, largest rises first" => "sort-by-change", "Symbol, alphabetical order" => "sort-by-change" }.each do |title, focused|
        find_link(title).send_keys(:enter)
        expect(page).to have_no_link(title)
        expect(page).to have_css("##{focused}:focus")
      end
      fill_in("search", with: "FUND")
      find_button("Search").send_keys(:enter)
      expect(page).to have_css("tbody tr", count: 1).and have_css("#search-submit:focus")
      find_link("ETFs").send_keys(:enter)
      expect(page).to have_css("#category-pill-etf.category-pill-active:focus")
    end

    it "keeps the search typed while the new list loads", :aggregate_failures do
      visit "/instruments"
      execute_script(<<~JS)
        addEventListener("turbo:before-fetch-request", (event) => {
          event.preventDefault()
          window.answer = event.detail.resume
        }, { once: true })
      JS
      find_link("Daily change, largest rises first").send_keys(:enter)
      fill_in "search", with: "fun"
      execute_script("answer()")
      expect(page).to have_css("th[aria-sort='descending']").and have_field("search", with: "fun", focused: true)

      page.active_element.send_keys("d", :enter)
      expect(page).to have_css(".search-results-header", text: "fund")
    end

    it "leaves the focus in the search field once the new list shows", :aggregate_failures do
      visit "/instruments"
      execute_script(<<~JS)
        const field = () => document.getElementById("search")
        addEventListener("turbo:frame-render", () => field().focus(), { capture: true, once: true })
      JS
      click_sort "Daily change, largest rises first"
      expect(page).to have_css("th[aria-sort='descending']").and have_field("search", focused: true)
    end

    it "searches in alphabetical order once the order is taken off", :aggregate_failures do
      visit "/instruments?sort=rises"
      click_sort "Symbol, alphabetical order"
      expect(page).to have_css("tbody tr:first-child", text: "AAA")

      search_for "name"
      expect(page).to have_css("tbody tr:first-child", text: "AAA").and have_css("th[aria-sort='none']")
    end
  end
end
