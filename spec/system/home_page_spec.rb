# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Home page" do
  before { driven_by(:rack_test) }

  describe "hero" do
    it "states one promise, and what the free plan gives", :aggregate_failures do
      visit root_path

      expect(page).to have_css("h1", count: 1)
      within(".home-hero") do
        expect(page).to have_css("h1", text: "Test an investing idea before you put money on it")
        expect(page).to have_text("Free: 10 tests a day, 1 alert and 1 saved search. No card.")
        expect(page).to have_no_text(/real.?time/i)
      end
    end

    it "leads to the three things the site does", :aggregate_failures do
      visit root_path

      { "Test your own rules" => new_arena_backtest_path, "Find the stocks" => screeners_path, "Get an email" => stock_alerts_path }
        .each { |step, address| expect(page.find(".home-hero")).to have_link(step, href: address) }
    end

    it "comes before the markets, as the first steps of a new member do", :aggregate_failures do
      seed_asset_values(create(:crypto, symbol: "BTC-USD", name: "Bitcoin"), [2.days.ago.to_date, Date.yesterday]) { { close: 100 } }
      visit root_path
      expect(page).to have_css(".home-hero ~ .market-strip")

      login_as(create(:user), scope: :user)
      visit root_path
      expect(page).to have_css(".first-steps ~ .market-strip")
    end

    it "takes a guest to sign up" do
      visit root_path

      within(".home-hero") { click_link "Create a free account" }

      expect(page).to have_current_path(new_user_registration_path)
    end

    it "cannot be dismissed" do
      visit root_path

      within(".home-hero") { expect(page).to have_no_css("button") }
    end

    context "with a signed-in user" do
      let(:user) { create(:user) }

      before { login_as(user, scope: :user) }

      it "asks a new member where to start, above the listing", :aggregate_failures do
        visit root_path

        expect(page).to have_css("h1", count: 1, text: "Where would you like to start?").and have_css("h2", text: "The most traded stocks")
        expect(page).to have_no_css(".home-hero")
        expect(page.all(".first-step").to_h { |step| [step.find(".first-step-name").text, step[:href]] }.to_a)
          .to eq([["Test your own rules", new_arena_backtest_path], ["Get an email at your price", indicator_alerts_path],
                  ["Find stocks", screeners_path], ["Make a watchlist", watchlist_path]])
      end

      it "goes straight to the listing once the member keeps something", :aggregate_failures do
        create(:watchlist_item, user: user)
        visit root_path

        expect(page).to have_css("h1", text: "Stock, ETF and crypto prices", count: 1).and have_css(".category-pills")
        expect(page).to have_no_link("Make a watchlist")
      end

      it "asks in the language of the address, on the home page alone", :aggregate_failures do
        visit "/fr"
        expect(page).to have_css("h1", text: "Par où commencer ?").and have_link("Créer une liste de favoris")

        visit root_path(category: "stock")
        expect(page).to have_no_link("Make a watchlist")
      end
    end

    context "outside the home page" do
      it "stays off the instruments listing" do
        visit instruments_path

        expect(page).to have_no_css(".home-hero")
        expect(page).to have_css("h1", text: "Stock, ETF and crypto prices").and have_css(".category-pills")
      end

      it "stays out of search results" do
        visit root_path(search: "apple")

        expect(page).to have_no_css(".home-hero")
      end

      it "stays out of a category listing" do
        visit root_path(category: "stock")

        expect(page).to have_no_css(".home-hero")
      end
    end

    context "in French" do
      it "states the same promise" do
        visit "/fr"

        within(".home-hero") do
          expect(page).to have_css("h1", text: "Testez vos idées d'investissement avant d'y mettre votre argent")
          expect(page).to have_no_text(/temps réel/i)
        end
      end

      it "takes a guest to sign up" do
        visit "/fr"

        within(".home-hero") { click_link "Créer un compte gratuit" }

        expect(page).to have_current_path(new_user_registration_path)
      end
    end
  end

  describe "the answers below the introduction" do
    include ActiveSupport::Testing::TimeHelpers

    before { travel_to Time.utc(2026, 12, 23, 12) }

    def answer(title) = page.find(".home-answer", text: title)

    def drift(symbol, step)
      days = Array.new(40) { |i| Date.new(2026, 12, 22) - (39 - i) }
      seed_asset_values(create(:stock, symbol: symbol), days) { |_date, i| { close: 100.0 + (step * i) } }
    end

    it "tells what a monthly plan became, in both languages, and leads to the simulation", :aggregate_failures do
      bars = { Date.new(2026, 10, 23) => 100, Date.new(2026, 11, 23) => 200, Date.new(2026, 12, 22) => 400 }
      [create(:etf, symbol: "SPY"), create(:etf, symbol: "IWDA.AS", currency: "EUR")].each do |fund|
        seed_asset_values(fund, bars.keys) { |date, _i| { close: bars[date] } }
      end

      visit "/fr"
      plan = answer("Et si vous aviez attendu une baisse ?")
      expect(plan).to have_text("200 € par mois sur le MSCI World (IWDA.AS) depuis octobre 2026 vaudraient 1 200 € aujourd'hui, pour 400 € versés.", normalize_ws: true)
      expect(plan).to have_text("En attendant à chaque fois un prix 10 % sous le plus haut atteint, vous auriez 400 €.", normalize_ws: true)

      visit root_path
      plan = answer("What if you had waited for a dip?")
      expect(plan).to have_text("$200 a month in the S&P 500 (SPY) since October 2026 would be worth $1,200 today, for $400 paid in.")
      expect(plan).to have_text("Waiting each time for a price 10% below the highest so far would have given $400.")
      expect(plan).to have_text("What it is worth").and have_text("What you paid in").and have_css("svg")
      plan.click_link "Change the amount, the asset or the dates"
      expect(page).to have_current_path(investment_simulations_path)
    end

    it "lists the stocks past a condition, and leads to all of them", :aggregate_failures do
      6.times { |i| drift("DOWN#{i}", -1.0) }
      visit root_path

      matches = answer("Find the stocks that meet your condition")
      expect(matches).to have_text("6 US stocks have lost far more than they gained lately").and have_css("tbody tr", count: 5)
      expect(matches).to have_link("Choose another condition", href: screeners_path)
      matches.click_link "See all 6"
      expect(page).to have_current_path("/screeners/oversold-stocks")
    end

    it "says whether Claude beats the S&P 500 so far, next to chance, and leads to the details", :aggregate_failures do
      opus, monkey = %w[claude_opus random_monkey].map { create(:arena_agent, strategy_key: it, horizon: "week") }
      { 0 => 3, 7 => -2, 14 => -1 }.each { |days, made| create(:arena_round, :on_record, agent: opus, day: Date.new(2026, 11, 2) + days, return_pct: made) }
      create(:arena_round, :on_record, agent: monkey, day: Date.new(2026, 11, 2), return_pct: 2)
      visit root_path

      claude = answer("Can an AI beat the S&P 500?")
      expect(claude).to have_text("So far, no. Claude, the AI made by Anthropic, invests fake money here every trading day. " \
                                  "Its models have beaten the index in 1 of their 3 rounds. " \
                                  "Over the same time, an agent that picks at random beat it in 1 of its 1.")
      expect(claude).to have_css("tbody tr", count: 2)
      claude.click_link "What Claude buys, and its rounds under way"
      expect(page).to have_current_path(arena_claude_path)
    end

    it "draws what the pages of figures say, and leads to each and to all of them", :aggregate_failures do
      visit root_path

      figures = page.find(".home-figures")
      expect(figures).to have_css("h2", text: "What the past says")
      expect(figures).to have_css("a[href='/holding-periods'] svg")
      figures.click_link "All #{MarketStatistics::PAGES.size} pages of figures"
      expect(page).to have_current_path(market_statistics_path)
    end

    it "asks nothing that it can't answer yet", :aggregate_failures do
      visit root_path

      expect(page).to have_css(".home-hero")
      expect(page).to have_no_css(".home-answer")
    end

    it "opens the list for a visitor, who finds the rest behind a link", :aggregate_failures do
      stub_const("Assets::IndexPage::SHORT", 2)
      create_list(:stock, 3)
      visit root_path
      expect(page).to have_css(".instrument-list tbody tr", count: 2)

      visit root_path(page: 1)
      expect(page).to have_css(".instrument-list tbody tr", count: 3)

      visit "/fr"
      click_link "Voir les 3 actifs"
      expect(page).to have_current_path("/fr/instruments")
    end

    it "ends with what is free and who makes the site, for visitors alone", :aggregate_failures do
      visit root_path
      within(".site-pitch") do
        expect(page).to have_css("h2", text: "Everything above is free to read").and have_link("Create a free account")
        expect(page).to have_link("About VantageLedger", href: about_path)
      end

      stub_const("Assets::IndexPage::SHORT", 2)
      create_list(:stock, 3)
      login_as(create(:user), scope: :user)
      visit root_path
      expect(page).to have_no_css(".site-pitch")
      expect(page).to have_css(".instrument-list tbody tr", count: 3)
    end
  end

  describe "the tested idea", :js do
    before do
      driven_by(:selenium_chrome_headless)
      accept_cookie_consent
      create(:arena_backtest, :example, example_key: "dip_in_uptrend", example_symbol: "AAPL", total_return_pct: 2, final_value: 102_000)
      create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "AAPL")
      create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "BTC-USD", total_return_pct: -3, final_value: 97_000)
    end

    def focused_text = page.evaluate_script("document.activeElement.textContent.trim()")

    it "changes for another idea or another asset without leaving the page, and says the answer aloud", :aggregate_failures do
      visit root_path
      expect(page).to have_css("#tested_idea", text: "Buy Apple after a sharp drop in a long rise.")
      expect(page).to have_css(".choice-card-answer", text: "No: simply holding Apple did better.")

      click_link "Golden cross"
      expect(page).to have_css(".choice-card-answer", text: "Yes: it did better than simply holding Apple.")
      expect(page).to have_css("[role=status]", text: "Yes: it did better than simply holding Apple.", visible: :all)

      within("#tested_idea") { click_link "Bitcoin" }
      expect(page).to have_css(".choice-card-answer", text: "No: it lost money, and simply holding Bitcoin did better.")
      expect(page.all("#tested_idea [aria-current]").map(&:text)).to eq(["Golden cross", "Bitcoin"])
      expect(focused_text).to eq("Bitcoin")
      expect(page).to have_current_path(root_path)
    end

    context "with the weekly tests of the stocks" do
      before do
        { "KO" => "The Coca-Cola Company", "PEP" => "PepsiCo Inc." }.each do |symbol, name|
          create(:stock, symbol: symbol, name: name)
          create(:arena_stock_result, :charted, example_key: "dip_in_uptrend", example_symbol: symbol)
          create(:arena_stock_result, :charted, example_key: "golden_cross", example_symbol: symbol, final_value: 210_000)
        end
      end

      def field = find_by_id("tested_stock")
      def verdict(text) = have_css(".choice-card-answer", text: text)

      it "tests the idea on the stock that a visitor looks up, then another idea on it", :aggregate_failures do
        visit root_path
        expect(field["placeholder"]).to eq("Any of 2 US stocks")
        field.send_keys("coca")
        find("#tested_stocks [role=option]", text: "The Coca-Cola Company").click

        expect(page).to verdict("No: simply holding The Coca-Cola Company did better.")
        expect(page).to have_css("#tested_idea .is-asset [aria-current]", text: "KO", exact_text: true)
        expect(page).to have_field("tested_stock", with: "", focused: false).and have_no_css("#tested_stocks [role=option]")

        within("#tested_idea") { click_link "Golden cross" }
        expect(page).to verdict("Yes: it did better than simply holding The Coca-Cola Company.")
        expect(page).to have_current_path(root_path)

        click_link "Change these rules"
        expect(page).to have_css("h1", text: "Test your own rules")
        page.go_back
        expect(page).to verdict("Yes: it did better than simply holding The Coca-Cola Company.")
      end

      it "goes from stock to stock with the keyboard, even with an Enter that comes before the suggestions", :aggregate_failures do
        visit root_path
        field.send_keys("pepsi")
        expect(page).to have_css("#tested_stocks [aria-selected=true]", text: "PepsiCo Inc.")
        field.send_keys(:enter)
        expect(page).to verdict("simply holding PepsiCo Inc. did better.")
        expect(page).to have_field("tested_stock", with: "", focused: true)

        field.send_keys("coca", :enter)
        expect(page).to verdict("simply holding The Coca-Cola Company did better.")
        expect(page).to have_current_path(root_path)
      end

      it "asks before it tests a stock whose name was misspelled", :aggregate_failures do
        visit root_path
        field.send_keys("pepsyco", :enter)
        expect(page).to have_css("#tested_stocks", text: "Did you mean").and have_css("#tested_stocks [aria-selected=true]", text: "PepsiCo Inc.")
        expect(page).to verdict("simply holding Apple did better.")

        field.send_keys(:enter)
        expect(page).to verdict("simply holding PepsiCo Inc. did better.")
      end

      it "says what is tested for a name that matches nothing, and stays on the page", :aggregate_failures do
        visit root_path
        field.send_keys("zzzz", :enter)

        expect(page).to have_css("#tested_stocks", text: "No tested asset matches “zzzz”.")
        expect(page).to have_css("[role=status]", text: "No tested asset matches “zzzz”.", visible: :all)
        expect(page).to have_current_path(root_path)
      end
    end

    it "opens the whole test, and has a visitor sign up for its emails", :aggregate_failures do
      visit root_path
      click_link "See the full test"
      expect(page).to have_css("h1", text: "Buy the dip on Apple")

      page.go_back
      click_button "Email me when it buys or sells"
      expect(page).to have_current_path(new_user_registration_path).and have_css("h1", text: "Create a free account")
    end

    it "gives both amounts of the month under the finger, in the place of the dates", :aggregate_failures do
      visit root_path
      expect(page).to have_css(".tested-idea .small-chart-keys", text: "Month by month, Mar 3 to Apr 30, 2025")
      find(".tested-idea .chart-reader").hover

      expect(page).to have_css(".tested-idea .chart-reading", text: "Mar 3, 2025 · Buy the dip $100,000 · Simply holding $100,000")
      expect(page).to have_no_text("Month by month")
    end

    it "fits a phone with either size of text, in both languages", :aggregate_failures do
      [root_path, "/fr"].product([390, 320], [16, 32]).each do |path, width, size|
        choose_text_size(size)
        emulate_width(width)
        visit path

        expect(page).to have_css("#tested_idea")
        expect(page_overflow).to eq(0), "#{path} at #{width} with a text of #{size}"
      end
    ensure
      choose_text_size(16)
      clear_emulated_width
    end
  end

  describe "the promise outside the hero" do
    it "repeats in the title, meta description and footer" do
      visit root_path

      expect(page).to have_title("Test investing ideas and get stock alerts | VantageLedger", exact: true)
      expect(page).to have_css("meta[name='description'][content*='ten years of daily closing prices']", visible: :all)
      within(".site-footer") { expect(page).to have_text("Test investing ideas, find stocks, get email alerts") }
    end

    it "repeats in French" do
      visit "/fr"

      expect(page).to have_title("Testez vos idées d'investissement en Bourse | VantageLedger", exact: true)
      expect(page).to have_css("meta[name='description'][content*='dix ans de cours de clôture quotidiens']", visible: :all)
      within(".site-footer") { expect(page).to have_text("Testez vos idées, trouvez des actions") }
    end
  end
end
