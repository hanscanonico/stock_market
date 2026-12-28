# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Watchlist" do
  before do
    driven_by(:rack_test)
  end

  let(:user) { create(:user) }
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

  describe "guest user" do
    it "does not see watchlist toggle on asset index" do
      create(:stock, symbol: "AAPL")
      visit instruments_path
      expect(page).to have_no_css(".watchlist-toggle")
    end

    it "is offered no watchlist beside the categories", :aggregate_failures do
      visit instruments_path
      expect(page).to have_css(".category-pill", text: "All").and have_no_link(I18n.t("nav.watchlist"))
    end

    it "is redirected to sign-in page for /watchlist" do
      visit watchlist_path
      expect(page).to have_current_path(new_user_session_path)
    end
  end

  describe "signed-in user" do
    before { login_as(user, scope: :user) }

    it "opens the watchlist from the asset list, and a category from the watchlist", :aggregate_failures do
      create(:watchlist_item, user: user, asset: stock)
      create(:crypto, symbol: "BTC-USD", name: "Bitcoin")
      visit instruments_path
      expect(page).to have_no_css(".navbar-links a[href='#{watchlist_path}']")
      expect(first(".category-pill").text).to eq("★ Watchlist")

      click_link "Watchlist"
      expect(page).to have_css("h1", text: "My watchlist").and have_css("tbody tr", count: 1, text: "Apple Inc.")
      expect(page).to have_css(".category-pill[aria-current=true]", count: 1, text: "Watchlist")
      expect(page).to have_css(".navbar-links .active", count: 1, text: "Markets")

      click_link "Crypto"
      expect(page).to have_css("h1", text: "Crypto").and have_css("tbody tr", count: 1, text: "Bitcoin")
      expect(page).to have_css(".category-pill[aria-current=true]", count: 1, text: "Crypto")

      click_link "All"
      expect(page).to have_css("tbody tr", count: 2).and have_current_path(instruments_path)
    end

    describe "watchlist page" do
      context "with an empty watchlist" do
        it "offers what many people follow, each with an empty star", :aggregate_failures do
          stock
          visit watchlist_path
          expect(page).to have_text("Press the star of what you own or follow.")
          expect(page).to have_css("tbody tr", count: 1, text: "Apple Inc.").and have_css(".watchlist-toggle:not(.active)")
          expect(page).to have_no_link("Scan my watchlist")
        end

        it "shows no table without any instrument to offer", :aggregate_failures do
          visit watchlist_path
          expect(page).to have_no_css("table").and have_select("Add an asset")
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

        it "shows the list first, then how its prices and emails work" do
          visit watchlist_path
          expect(find("main").text).to match(/My watchlist.*AAPL.*Prices follow.*Big moves on your watchlist.*Email me/m)
        end

        it "asks for an email about big moves, then for none", :aggregate_failures do
          visit watchlist_path
          select "5% or more in a day", from: "Email me about big moves"
          click_button "Save"
          expect(page).to have_text("We'll email you when an asset on your watchlist moves 5% or more in a day.")
          expect(page).to have_select("Email me about big moves", selected: "5% or more in a day")

          select "No email", from: "Email me about big moves"
          click_button "Save"
          expect(page).to have_text("No emails about your watchlist.")
        end

        context "with a browser", :js do
          before { driven_by(:selenium_chrome_headless) }

          it "answers beside the setting, on the page as it was", :aggregate_failures do
            visit watchlist_path
            page.execute_script("document.querySelector('.assets-table').classList.add('already-drawn')")
            select "5% or more in a day", from: "Email me about big moves"
            click_button "Save"

            saved = "Done. We'll email you when an asset on your watchlist moves 5% or more in a day."
            expect(page).to have_css("#announcements", exact_text: saved)
            within("section", text: "Big moves on your watchlist") do
              expect(page).to have_css(".alert", text: saved)
              expect(page).to have_css("[data-controller=push-notifications]").and have_css("#save_watchlist_moves:focus")
            end
            expect(page).to have_css(".assets-table.already-drawn")
          end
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

    describe "stars of the pages that list or show instruments" do
      before do
        create(:stock, symbol: "MSFT")
        create(:watchlist_item, user: user, asset: stock)
        create(:watchlist_item, asset: Asset.find_by_symbol("MSFT"))
      end

      it "fills only the star of the asset this user watches on the index", :aggregate_failures do
        visit instruments_path
        expect(page).to have_css(".watchlist-toggle", count: 2)
        expect(page).to have_css(".watchlist-toggle.active", count: 1)
        expect(find("tr", text: "AAPL")).to have_css(".watchlist-toggle.active")
      end

      it "reads the watchlist once for all the stars of the index" do
        queries = []
        record = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?('FROM "watchlist_items"') }
        ActiveSupport::Notifications.subscribed(record, "sql.active_record") { visit instruments_path }
        expect(queries.size).to eq(1)
      end

      it "removes the asset from the watchlist through its star on the index" do
        visit instruments_path
        expect { find(".watchlist-toggle.active").click }.to change { user.watchlist_items.count }.to(0)
      end

      it "fills the star of a watched asset on its own page", :aggregate_failures do
        visit instrument_path("AAPL")
        expect(page).to have_css(".watchlist-toggle.active")
        visit instrument_path("MSFT")
        expect(page).to have_css(".watchlist-toggle:not(.active)")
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

    describe "the pill inside the frame of the list", :js do
      before do
        driven_by(Capybara.javascript_driver)
        login_as(user, scope: :user)
      end

      it "opens the watchlist as a whole page from a category, and goes back to it", :aggregate_failures do
        create(:watchlist_item, user: user, asset: stock)
        create(:crypto, symbol: "BTC-USD", name: "Bitcoin")
        visit instruments_path(category: "crypto")
        wait_for_turbo { find_by_id("category-pill-watchlist").click }
        expect(page).to have_css("h1", text: "My watchlist").and have_css("tbody tr", count: 1, text: "Apple Inc.")

        wait_for_turbo { page.go_back }
        expect(page).to have_css("h1", text: "Crypto").and have_css("tbody tr", count: 1, text: "Bitcoin")
      end
    end

    describe "the star from the keyboard", :js do
      before do
        driven_by(Capybara.javascript_driver)
        login_as(user, scope: :user)
      end

      it "keeps the focus and says what it does next", :aggregate_failures do
        stock
        visit instruments_path

        find_button("Add to watchlist").send_keys(:enter)
        expect(page).to have_css(".watchlist-toggle.active:focus[aria-label='Remove from watchlist, AAPL']")

        find_button("Remove from watchlist").send_keys(:enter)
        expect(page).to have_css(".watchlist-toggle:not(.active):focus[aria-label='Add to watchlist, AAPL']")
      end
    end
  end
end
