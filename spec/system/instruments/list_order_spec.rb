# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The order of the instrument list" do
  before do
    { "AAA" => 1.5, "BBB" => -4, "CCC" => 7 }.each { |symbol, change| priced(:stock, symbol, change) }
    priced(:etf, "FUND", 9)
  end

  def priced(type, symbol, change, price: 50, date: Date.new(2026, 12, 21))
    create(type, symbol: symbol, name: "#{symbol} name", currency: "USD", current_price: price, current_price_date: date,
                 daily_change_percent: change)
  end

  def symbols = all(".instrument-name .row-link").map { |link| link[:href].split("/").last }
  def current_order = all(".list-orders [aria-current]").pluck(:id)

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "goes from the most traded to the biggest gains, the biggest losses and the alphabet, within a category", :aggregate_failures do
      visit "/instruments?category=stock"
      expect(page).to have_text("Ranked by the money traded on the last full day.").and have_css("#list-order-default[aria-current]", text: "Most traded")

      click_link "Biggest gains"
      expect(symbols).to eq(%w[CCC AAA BBB])
      expect(page).to have_css("th[aria-sort='descending']", text: "1 day")

      click_link "Biggest losses"
      expect(symbols).to eq(%w[BBB AAA CCC])
      expect(page).to have_css("th[aria-sort='ascending']", text: "1 day")
      expect(current_order).to eq(["list-order-falls"])

      click_link "A to Z"
      expect(symbols).to eq(%w[AAA BBB CCC])
      expect(page).to have_css("th[aria-sort='ascending']", text: "Name", count: 1).and have_css("th[aria-sort]", count: 1)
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
      expect(all("td.asset-table-change").map { |cell| cell.text.squish }).to eq(["▲ +0.05 pt", "▲ +0.03 pt", "▼ -0.01 pt"])

      visit "/instruments?sort=rises"
      expect(symbols).to eq(%w[FUND CCC AAA LONG SHORT FALLING BBB])
      visit "/instruments?sort=falls"
      expect(symbols).to eq(%w[BBB FALLING SHORT LONG AAA CCC FUND])
    end

    it "keeps the order in the other categories, the next page and a search, until the way out of it", :aggregate_failures do
      26.times { |index| priced(:stock, format("S%02d", index), -5 - index) }
      visit "/fr/instruments?sort=falls&search=name"
      expect(symbols.first).to eq("S25")

      click_link "2"
      expect(symbols.last).to eq("FUND")
      expect(page).to have_css(".pager-size input[name='sort'][value='falls']", visible: :all)
      within(".category-pills") { click_link "ETF" }
      expect(page).to have_css("h1", text: /1 résultat pour «.name.»/).and have_css("th[aria-sort='ascending']", text: "1 jour")

      click_link "Afficher tous les actifs"
      expect(page).to have_css("h1", text: "Cours des actions, ETF et cryptos").and have_css("#list-order-default[aria-current]", text: "Les plus échangés")
      expect(page).to have_current_path("/fr/instruments")
    end

    it "keeps sorted lists out of search engines and ignores an unknown order", :aggregate_failures do
      visit "/instruments?sort=rises"
      expect(page).to have_css("meta[name='robots'][content*='noindex']", visible: :all)

      visit "/instruments?sort=price"
      expect(current_order).to eq(["list-order-default"])
      expect(page).to have_no_css("meta[name='robots'][content*='noindex']", visible: :all)
    end
  end

  context "with JavaScript", :js do
    it "opens the sorted list from the home page, under its own title", :aggregate_failures do
      visit "/"
      click_link "Biggest gains"

      expect(page).to have_css("tbody tr:first-child", text: "FUND").and have_no_css(".home-hero")
      expect(page).to have_current_path("/instruments?sort=rises")
      expect(page).to have_title("Stock, ETF, crypto and forex prices | VantageLedger")
    end

    it "keeps the order from one category to another and back, under the title and the address of each", :aggregate_failures do
      visit "/instruments"
      wait_for_turbo { click_link "Biggest gains" }
      wait_for_turbo { click_link "Stocks" }
      expect(page).to have_css("tbody tr:first-child", text: "CCC").and have_title("Stock prices | VantageLedger")
      expect(page).to have_current_path("/instruments?category=stock&sort=rises")

      wait_for_turbo { within(".category-pills") { click_link "ETFs" } }
      expect(page).to have_css("tbody tr", count: 1, text: "FUND").and have_title("ETF prices | VantageLedger")

      page.go_back
      expect(page).to have_css("tbody tr:first-child", text: "CCC").and have_title("Stock prices | VantageLedger")
      expect(page).to have_current_path("/instruments?category=stock&sort=rises")
    end

    it "leaves the keyboard focus where it was, or on the first order after a change of page", :aggregate_failures do
      26.times { |index| priced(:stock, format("S%02d", index), -5) }
      visit "/instruments"

      find_link("Biggest gains").send_keys(:enter)
      expect(page).to have_css("th[aria-sort='descending']").and have_css("#list-order-rises:focus")
      find_link("ETFs").send_keys(:enter)
      expect(page).to have_css("#category-pill-etf.category-pill-active:focus")
      find_link("All").send_keys(:enter)
      find(".pager-numbers a", text: "2").send_keys(:enter)
      expect(page).to have_css("tbody tr", count: 5).and have_css("#list-order-default:focus")
    end

    it "leaves the focus in the search box of the header while a new list comes", :aggregate_failures do
      visit "/instruments"
      execute_script(<<~JS)
        addEventListener("turbo:before-fetch-request", (event) => {
          event.preventDefault()
          window.answer = event.detail.resume
        }, { once: true })
      JS
      find_link("Biggest gains").send_keys(:enter)
      find_field("q").send_keys("fun")
      execute_script("answer()")

      expect(page).to have_css("th[aria-sort='descending']").and have_field("q", with: "fun", focused: true)
    end
  end
end
