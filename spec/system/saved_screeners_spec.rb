# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Saved Screeners", :js do
  let(:user) { create(:user, :pro) }
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

  before do
    20.times do |i|
      create(:stock_value, asset: stock, date: (25 - i).days.ago, close: 100.0 + (i * 2.0))
    end
    login_as(user, scope: :user)
    accept_cookie_consent
  end

  describe "saving a screen from the results panel" do
    it "creates the screen and lists it with its daily email" do
      visit screeners_path

      select I18n.t("assets.show.rsi.title"), from: "indicator_kind"
      fill_in "period", with: "14"
      select I18n.t("alerts.comparators.is_above"), from: "comparator"
      fill_in "threshold", with: "1"
      click_button I18n.t("screener.form.scan")

      expect(page).to have_text(I18n.t("screener.results.title"))
      fill_in "saved_screener[name]", with: "Momentum watch"
      click_button I18n.t("saved_screeners.form.save")

      expect(page).to have_current_path(saved_screeners_path)
      expect(page).to have_text("Momentum watch")
      expect(page).to have_text("RSI (14) is above 1 · All assets").and have_text("New matches by email, once a day")
    end
  end

  describe "what the last run found" do
    it "is named with links, and stays as the search is paused", :aggregate_failures do
      gold = create(:commodity, symbol: "GC=F", name: "Gold")
      create(:saved_screener, user: user, name: "Trend", last_run_at: 1.hour.ago, last_match_count: 2, last_matched_asset_ids: [stock.id, gold.id])
      visit saved_screeners_path

      within(".saved-screen") do
        expect(page).to have_text("2 matches on the last run")
        expect(page).to have_link("AAPL", href: "/instruments/AAPL").and(have_link("Gold", href: "/instruments/GC=F"))
        click_button "Pause"
        expect(page).to have_button("Resume").and(have_link("AAPL"))
      end
    end
  end

  describe "scanning the watchlist" do
    let(:unwatched) { create(:stock, symbol: "MSFT", name: "Microsoft Corporation") }

    before do
      seed_asset_values(unwatched, Array.new(20) { |i| (25 - i).days.ago.to_date }) { |_date, i| { close: 100.0 + i } }
      create(:watchlist_item, user: user, asset: stock)
    end

    it "goes from the watchlist to its matches, then saves the screen", :aggregate_failures do
      visit watchlist_path
      click_link I18n.t("watchlist.scan")

      expect(page).to have_select("category", selected: I18n.t("categories.watchlist"))
      select I18n.t("assets.show.rsi.title"), from: "indicator_kind"
      select I18n.t("alerts.comparators.is_above"), from: "comparator"
      fill_in "threshold", with: "1"
      click_button I18n.t("screener.form.scan")

      within "#screener_results" do
        expect(page).to have_link("AAPL")
        expect(page).to have_no_link("MSFT")
      end

      fill_in "saved_screener[name]", with: "Momentum in my list"
      click_button I18n.t("saved_screeners.form.save")

      expect(page).to have_css(".saved-screen", text: "· My watchlist")
      expect(SavedScreener.sole.category).to eq("watchlist")
    end
  end

  describe "saving a screen scanned after switching from an indicator to a number" do
    it "saves the number alone" do
      visit screeners_path

      select I18n.t("assets.show.rsi.title"), from: "indicator_kind"
      select I18n.t("alerts.comparators.is_above"), from: "comparator"
      select I18n.t("assets.show.sma.title"), from: "compare_kind"
      select "A number", from: "compare_kind"
      fill_in "threshold", with: "1"
      click_button I18n.t("screener.form.scan")

      expect(page).to have_text(I18n.t("screener.results.title"))
      fill_in "saved_screener[name]", with: "Momentum watch"
      click_button I18n.t("saved_screeners.form.save")

      expect(page).to have_current_path(saved_screeners_path)
      expect(SavedScreener.sole).to have_attributes(threshold: 1, compare_kind: nil, compare_period: nil,
                                                    compare_output: nil)
    end
  end

  describe "running a saved search that compares with an indicator" do
    before { create(:saved_screener, :series_comparison, user: user, comparator: "is_above") }

    it "loads it into the form and scans only what is on show", :aggregate_failures do
      visit saved_screeners_path
      click_link I18n.t("saved_screeners.actions.run_now")

      expect(page).to have_select("compare_kind", selected: I18n.t("assets.show.sma.title"))
      expect(page).to have_field("compare_period", with: "50")
      expect(page).to have_field("threshold", disabled: true, visible: :hidden)

      select "A number", from: "compare_kind"
      fill_in "threshold", with: "1"
      click_button I18n.t("screener.form.scan")

      within "#screener_results" do
        expect(page).to have_text(stock.symbol)
        expect(find_link(I18n.t("screener.results.table.symbol"))[:href]).not_to include("compare_")
      end
    end
  end

  describe "managing saved searches" do
    let!(:screener) { create(:saved_screener, :notifying, user: user, name: "Oversold watch") }

    it "toggles the email and active state, then deletes", :aggregate_failures do
      visit saved_screeners_path

      expect(page).to have_text("New matches by email, once a day").and have_no_css(".badge-info")
      click_button "Stop the emails"
      expect(page).to have_button("Email me new matches").and have_no_text("New matches by email, once a day")

      click_button I18n.t("saved_screeners.actions.pause")
      expect(page).to have_css(".badge-info", text: /#{I18n.t('saved_screeners.status.paused')}/i)

      accept_confirm do
        click_button I18n.t("saved_screeners.actions.delete")
      end
      expect(page).to have_text(I18n.t("saved_screeners.index.empty"))
    end

    it "keeps the keyboard's place on the button pressed, and on what replaces a deleted screen", :aggregate_failures do
      other = create(:saved_screener, user: user, name: "Other screen")
      visit saved_screeners_path

      row = "#saved_screener_#{screener.id}"
      within(row) { find_button(I18n.t("saved_screeners.actions.disable_email")).send_keys(:enter) }
      expect(page).to have_css("#{row} button:focus", text: I18n.t("saved_screeners.actions.enable_email"))

      within(row) { find_button("Pause").send_keys(:enter) }
      expect(page).to have_css("#{row} button:focus", text: "Resume")

      accept_confirm { within(row) { find_button("Delete").send_keys(:enter) } }
      expect(page).to have_css("p.alert-row:focus", text: "Saved search deleted.")

      accept_confirm { within("#saved_screener_#{other.id}") { find_button("Delete").send_keys(:enter) } }
      expect(page).to have_css("p:focus", text: I18n.t("saved_screeners.index.empty"))
      expect(page).to have_button("Save this search", count: 4)
    end
  end

  describe "running a saved search" do
    let!(:screener) do
      create(:saved_screener, user: user, name: "Oversold watch",
                              comparator: "is_above", threshold: 1)
    end

    it "offers rename and delete instead of the create form", :aggregate_failures do
      visit saved_screeners_path
      click_link I18n.t("saved_screeners.actions.run_now")

      expect(page).to have_text(I18n.t("screener.results.title"))
      expect(page).to have_no_field("saved_screener[name]", placeholder: I18n.t("saved_screeners.form.name_placeholder"))

      fill_in "saved_screener[name]", with: "Momentum watch"
      click_button I18n.t("saved_screeners.form.rename")
      expect(page).to have_text(I18n.t("saved_screeners.flash.renamed"))
      expect(screener.reload.name).to eq("Momentum watch")

      accept_confirm do
        click_button I18n.t("saved_screeners.actions.delete")
      end
      expect(page).to have_text(I18n.t("saved_screeners.flash.deleted"))
      expect(page).to have_field("saved_screener[name]", placeholder: I18n.t("saved_screeners.form.name_placeholder"))
    end
  end

  describe "running a screen saved on the watchlist" do
    before do
      unwatched = create(:stock, symbol: "MSFT")
      20.times { |i| create(:stock_value, asset: unwatched, date: (25 - i).days.ago, close: 100.0 + (i * 2.0)) }
      create(:watchlist_item, user: user, asset: stock)
      create(:saved_screener, user: user, category: "watchlist", comparator: "is_above", threshold: 1)
    end

    it "scans the watchlist alone", :aggregate_failures do
      visit saved_screeners_path
      click_link I18n.t("saved_screeners.actions.run_now")

      within("#screener_results") do
        expect(page).to have_text("AAPL")
        expect(page).to have_no_text("MSFT")
      end
    end
  end

  describe "free user at the saved-screen quota" do
    let(:user) { create(:user) }
    let!(:screener) { create(:saved_screener, user: user, name: "My only screen") }

    it "shows the upgrade gate instead of the save form after a scan" do
      visit screeners_path(indicator_kind: "rsi", period: 14, output: "value",
                           comparator: "is_above", threshold: "1")

      expect(page).to have_text(I18n.t("gates.saved_screener_limit"))
      expect(page).to have_no_button(I18n.t("saved_screeners.form.save"))
    end

    it "shows the Pro email gate on the list, linking to pricing" do
      visit saved_screeners_path

      expect(page).to have_no_button(I18n.t("saved_screeners.actions.disable_email"))
      click_link I18n.t("saved_screeners.notify_pro_gate")
      expect(page).to have_current_path(new_subscription_path)
    end
  end
end
