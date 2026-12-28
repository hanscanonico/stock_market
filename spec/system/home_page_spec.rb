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
        expect(page).to have_text("Free: 10 tests a day, 1 alert and 1 saved screen. No card.")
        expect(page).to have_no_text(/real.?time/i)
      end
    end

    it "leads to the three things the site does", :aggregate_failures do
      visit root_path

      { "Test your own rules" => new_arena_backtest_path, "Find the stocks" => screeners_path, "Get an email" => stock_alerts_path }
        .each { |step, address| expect(page.find(".home-hero")).to have_link(step, href: address) }
    end

    it "comes before the markets, which a member sees first", :aggregate_failures do
      seed_asset_values(create(:crypto, symbol: "BTC-USD", name: "Bitcoin"), [2.days.ago.to_date, Date.yesterday]) { { close: 100 } }
      visit root_path
      expect(page).to have_css(".home-hero ~ .market-strip")

      login_as(create(:user), scope: :user)
      visit root_path
      expect(page).to have_css(".market-strip ~ .first-steps")
    end

    it "takes a guest to sign up" do
      visit root_path

      within(".home-hero") { click_link "Create a free account" }

      expect(page).to have_current_path(new_user_registration_path)
    end

    it "reaches the Alpha Arena leaderboard without an account" do
      visit root_path

      within(".home-part") { click_link "Alpha Arena" }

      expect(page).to have_current_path(alpha_arena_path)
    end

    it "says whether Claude beats the S&P 500 so far, and leads to the details" do
      opus = create(:arena_agent, strategy_key: "claude_opus", horizon: "week")
      { 0 => 3, 7 => -2, 14 => -1 }.each do |days, made|
        monday = Date.new(2026, 11, 2) + days
        create(:arena_round, agent: opus, status: "settled", started_on: monday, ends_on: monday + 6,
                             return_pct: made, benchmark_return_pct: 1)
      end
      visit root_path

      within(".home-part") do
        expect(page).to have_text("So far, no. Trading fake money, its models beat the index in 1 of 3 rounds.")
        click_link "Can Claude beat the S&P 500?"
      end

      expect(page).to have_current_path(arena_claude_path)
    end

    it "gives no answer about Claude before its first finished round" do
      visit root_path

      expect(page).to have_css(".home-part", text: "Its models trade fake money every trading day. Their first rounds are still running.")
    end

    it "reaches the investment simulation without an account" do
      visit root_path

      within(".home-part") { click_link "Investment simulation" }

      expect(page).to have_current_path(investment_simulations_path)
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
        { "Make a watchlist" => watchlist_path, "Get an email at your price" => indicator_alerts_path,
          "Find stocks by indicator" => screeners_path, "Test a trading strategy" => arena_backtests_path }
          .each { |step, address| expect(page).to have_link(step, href: address) }
      end

      it "goes straight to the listing once the member keeps something", :aggregate_failures do
        create(:watchlist_item, user: user)
        visit root_path

        expect(page).to have_css("h1", text: "Assets", count: 1).and have_css(".category-pills")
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
        expect(page).to have_css("h1", text: "Assets").and have_css(".category-pills")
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

      it "reaches the French leaderboard" do
        visit "/fr"

        within(".home-part") { click_link "Alpha Arena" }

        expect(page).to have_current_path("/fr/alpha-arena")
      end

      it "reaches the simulation" do
        visit "/fr"

        within(".home-part") { click_link "Simulation" }

        expect(page).to have_current_path("/fr/investment_simulations")
      end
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
      expect(page).to have_css(".tested-idea-verdict", text: "No: simply holding Apple did better.")

      click_link "Golden cross"
      expect(page).to have_css(".tested-idea-verdict", text: "Yes: it did better than simply holding Apple.")
      expect(page).to have_css("[role=status]", text: "Yes: it did better than simply holding Apple.", visible: :all)

      within("#tested_idea") { click_link "Bitcoin" }
      expect(page).to have_css(".tested-idea-verdict", text: "No: it lost money, and simply holding Bitcoin did better.")
      expect(page.all("#tested_idea [aria-current]").map(&:text)).to eq(["Golden cross", "Bitcoin"])
      expect(focused_text).to eq("Bitcoin")
      expect(page).to have_current_path(root_path)
    end

    it "opens the whole test, and has a visitor sign up for its emails", :aggregate_failures do
      visit root_path
      click_link "See the full test"
      expect(page).to have_css("h1", text: "Buy the dip on Apple")

      page.go_back
      click_button "Email me when it buys or sells"
      expect(page).to have_current_path(new_user_registration_path).and have_css("h1", text: "Create a free account")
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
