# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Home page" do
  before { driven_by(:rack_test) }

  describe "hero" do
    it "states one promise for US stock investors" do
      visit root_path

      expect(page).to have_css("h1", count: 1)
      within(".home-hero") do
        expect(page).to have_css("h1", text: /US stock/)
        expect(page).to have_no_text(/real.?time/i)
      end
    end

    it "takes a guest to sign up" do
      visit root_path

      within(".home-hero") { click_link "Create a free account" }

      expect(page).to have_current_path(new_user_registration_path)
    end

    it "reaches the Alpha Arena leaderboard without an account" do
      visit root_path

      within(".home-hero") { click_link "Alpha Arena" }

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

      within(".home-hero") do
        expect(page).to have_text("So far, no. Trading fake money, its models beat the index in 1 of 3 rounds.")
        click_link "Can Claude beat the S&P 500?"
      end

      expect(page).to have_current_path(arena_claude_path)
    end

    it "gives no answer about Claude before its first finished round" do
      visit root_path

      expect(page).to have_css(".home-hero", text: "Its models trade fake money every trading day. Their first rounds are still running.")
    end

    it "reaches the investment simulation without an account" do
      visit root_path

      within(".home-hero") { click_link "Investment simulation" }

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
          expect(page).to have_css("h1", text: /une action remplit/)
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

        within(".home-hero") { click_link "Alpha Arena" }

        expect(page).to have_current_path("/fr/alpha-arena")
      end

      it "reaches the simulation" do
        visit "/fr"

        within(".home-hero") { click_link "Simulation" }

        expect(page).to have_current_path("/fr/investment_simulations")
      end
    end
  end

  describe "the promise outside the hero" do
    it "repeats in the title, meta description and footer" do
      visit root_path

      expect(page).to have_title("Email alerts and screens for US stocks | VantageLedger", exact: true)
      expect(page).to have_css("meta[name='description'][content*='US stock']", visible: :all)
      within(".site-footer") { expect(page).to have_text("US stocks") }
    end

    it "repeats in French" do
      visit "/fr"

      expect(page).to have_title("Alertes e-mail et screener pour les marchés financiers | VantageLedger", exact: true)
      expect(page).to have_css("meta[name='description'][content*='une action atteint votre prix']", visible: :all)
      within(".site-footer") { expect(page).to have_text("marchés financiers") }
    end
  end
end
