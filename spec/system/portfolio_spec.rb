# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Portfolio", type: :system do
  before do
    driven_by(:rack_test)
  end

  let(:user) { create(:user) }
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

  describe "guest user" do
    it "sees the Portfolio nav link" do
      visit root_path
      within ".navbar-nav" do
        expect(page).to have_link(I18n.t("nav.portfolio"))
      end
    end

    it "shows the signup CTA on /holdings" do
      visit holdings_path
      expect(page).to have_content(I18n.t("gates.portfolio_signup"))
    end

    it "does not show the holdings table" do
      visit holdings_path
      expect(page).not_to have_selector("table.assets-table")
    end

    it "does not show the Add button" do
      visit holdings_path
      expect(page).not_to have_link(I18n.t("portfolio.actions.add"))
    end
  end

  describe "signed-in user" do
    before { login_as(user, scope: :user) }

    it "sees portfolio link in navbar" do
      visit root_path
      expect(page).to have_link(I18n.t("nav.portfolio"))
    end

    describe "portfolio index page" do
      context "with no holdings" do
        it "shows empty state message" do
          visit holdings_path
          expect(page).to have_text(I18n.t("portfolio.empty"))
          expect(page).to have_link(I18n.t("portfolio.actions.add"))
        end
      end

      context "with holdings" do
        before do
          create(:holding, user: user, asset: stock, shares: 10, average_price: 100)
        end

        it "shows the holding in the table" do
          visit holdings_path
          expect(page).to have_text("AAPL")
          expect(page).to have_text("Apple Inc.")
        end

        it "shows the add holding button" do
          visit holdings_path
          expect(page).to have_link(I18n.t("portfolio.actions.add"))
        end

        it "shows summary cards" do
          visit holdings_path
          expect(page).to have_text(I18n.t("portfolio.summary.total_invested"))
          expect(page).to have_text(I18n.t("portfolio.summary.current_value"))
        end
      end
    end

    describe "adding a holding" do
      it "shows the add holding form" do
        visit new_holding_path
        expect(page).to have_text(I18n.t("portfolio.new.title"))
      end

      it "adds a holding successfully" do
        stock
        visit new_holding_path

        select "Apple Inc.", from: "holding[symbol]"
        fill_in "holding[shares]", with: "10"
        fill_in "holding[average_price]", with: "150"

        expect { click_button I18n.t("portfolio.form.save") }.to change(Holding, :count).by(1)
        expect(page).to have_current_path(holdings_path)
        expect(page).to have_text(I18n.t("portfolio.flash.created"))
      end
    end

    describe "editing a holding" do
      let!(:holding) { create(:holding, user: user, asset: stock, shares: 10) }

      it "updates the holding" do
        visit edit_holding_path(holding)
        fill_in "holding[shares]", with: "20"
        click_button I18n.t("portfolio.form.save")

        expect(holding.reload.shares).to eq(20)
        expect(page).to have_current_path(holdings_path)
        expect(page).to have_text(I18n.t("portfolio.flash.updated"))
      end
    end

    describe "deleting a holding" do
      let!(:holding) { create(:holding, user: user, asset: stock) }

      it "deletes the holding" do
        visit holdings_path

        expect do
          click_button I18n.t("portfolio.actions.delete")
        end.to change(Holding, :count).by(-1)

        expect(page).to have_current_path(holdings_path)
        expect(page).to have_text(I18n.t("portfolio.flash.deleted"))
      end
    end
  end
end
