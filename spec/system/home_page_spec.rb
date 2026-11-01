# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Home page", type: :system do
  before { driven_by(:rack_test) }

  describe "hero" do
    it "states one promise for US stock investors" do
      visit root_path

      expect(page).to have_css("h1", count: 1)
      within(".home-hero") do
        expect(page).to have_css("h1", text: /US stock/)
        expect(page).not_to have_text(/real.?time/i)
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

    it "reaches the investment simulation without an account" do
      visit root_path

      within(".home-hero") { click_link "Investment Simulation" }

      expect(page).to have_current_path(investment_simulations_path)
    end

    it "cannot be dismissed" do
      visit root_path

      within(".home-hero") { expect(page).not_to have_css("button") }
    end

    context "with a signed-in user" do
      before { login_as(create(:user), scope: :user) }

      it "goes straight to the listing" do
        visit root_path

        expect(page).not_to have_css(".home-hero")
        expect(page).to have_css(".search-container")
      end
    end

    context "outside the home page" do
      it "stays off the instruments listing" do
        visit instruments_path

        expect(page).not_to have_css(".home-hero")
        expect(page).to have_css(".search-container")
      end

      it "stays out of search results" do
        visit root_path(search: "apple")

        expect(page).not_to have_css(".home-hero")
      end

      it "stays out of a category listing" do
        visit root_path(category: "stock")

        expect(page).not_to have_css(".home-hero")
      end
    end

    context "in French" do
      it "states the same promise" do
        visit "/fr"

        within(".home-hero") do
          expect(page).to have_css("h1", text: /actions? américaines?/)
          expect(page).not_to have_text(/temps réel/i)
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

        expect(page).to have_current_path(investment_simulations_path)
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

      expect(page).to have_title("Alertes e-mail et screener pour les actions américaines | VantageLedger", exact: true)
      expect(page).to have_css("meta[name='description'][content*='action américaine']", visible: :all)
      within(".site-footer") { expect(page).to have_text("actions américaines") }
    end
  end
end
