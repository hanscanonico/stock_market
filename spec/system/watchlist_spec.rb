# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Watchlist", type: :system do
  before do
    driven_by(:rack_test)
  end

  let(:user) { create(:user) }
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

  describe "guest user" do
    it "does not see watchlist toggle on asset index" do
      create(:stock, symbol: "AAPL")
      visit instruments_path
      expect(page).not_to have_css(".watchlist-toggle")
    end

    it "does not see watchlist link in navbar" do
      visit root_path
      expect(page).not_to have_link(I18n.t("nav.watchlist"))
    end

    it "is redirected to sign-in page for /watchlist" do
      visit watchlist_path
      expect(page).to have_current_path(new_user_session_path)
    end
  end

  describe "signed-in user" do
    before { login_as(user, scope: :user) }

    it "sees watchlist link in navbar" do
      visit root_path
      expect(page).to have_link(I18n.t("nav.watchlist"))
    end

    describe "watchlist page" do
      context "with an empty watchlist" do
        it "shows empty state message" do
          visit watchlist_path
          expect(page).to have_text(I18n.t("watchlist.empty"))
          expect(page).to have_link(I18n.t("nav.assets"))
        end
      end

      context "with watchlist items" do
        before do
          create(:watchlist_item, user: user, asset: stock)
        end

        it "shows the watched asset" do
          visit watchlist_path
          expect(page).to have_text("AAPL")
          expect(page).to have_text("Apple Inc.")
        end

        it "shows filled star toggle for watched asset" do
          visit watchlist_path
          expect(page).to have_css(".watchlist-toggle.active")
        end

        it "links the symbol through the shared asset row" do
          visit watchlist_path
          expect(page).to have_css("a.row-link[href='#{instrument_path(stock.symbol)}']", text: "AAPL")
        end

        context "with a rising asset" do
          let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", daily_change_percent: 2.5) }

          it "shows the upward direction glyph" do
            visit watchlist_path
            expect(page).to have_css(".asset-table-change .positive", text: "▲")
          end
        end
      end
    end

    describe "adding an asset to watchlist from index" do
      it "shows the watchlist toggle on the asset index" do
        create(:stock, symbol: "AAPL")
        visit instruments_path
        expect(page).to have_css(".watchlist-toggle")
      end

      it "adds asset to watchlist on star click" do
        stock
        visit instruments_path

        expect do
          find(".watchlist-toggle").click
        end.to change(WatchlistItem, :count).by(1)
      end
    end

    describe "removing an asset from watchlist" do
      before do
        create(:watchlist_item, user: user, asset: stock)
      end

      it "removes asset from watchlist on filled star click on watchlist page" do
        visit watchlist_path

        expect do
          find(".watchlist-toggle.active").click
        end.to change(WatchlistItem, :count).by(-1)
      end
    end
  end
end
