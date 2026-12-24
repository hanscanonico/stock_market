# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stock screener", :js do
  let(:pro_user) { create(:user, :pro) }
  let(:free_user) { create(:user) }
  let!(:stock_a) { create(:stock) }
  let!(:stock_b) { create(:stock) }

  before do
    # Give stock_a a strong uptrend so RSI > 50
    seed_asset_values(stock_a, (0..19).map { |i| (25 - i).days.ago.to_date }) do |_date, i|
      { close: 100.0 + (i * 3.0) }
    end

    # Give stock_b a downtrend so RSI < 50
    seed_asset_values(stock_b, (0..19).map { |i| (25 - i).days.ago.to_date }) do |_date, i|
      { close: 200.0 - (i * 3.0) }
    end
  end

  describe "pro user" do
    before do
      login_as(pro_user, scope: :user)
      visit screeners_path
    end

    it "shows the screener form without a free scan counter", :aggregate_failures do
      expect(page).to have_css("select[name='indicator_kind']")
      expect(page).to have_button(I18n.t("screener.form.scan"))
      expect(page).to have_no_text("free scan")
    end

    describe "running a scan" do
      before do
        select I18n.t("assets.show.rsi.title"), from: "indicator_kind"
        select "is above", from: "comparator"
        fill_in "threshold", with: "1"
        click_button I18n.t("screener.form.scan")
      end

      it "shows results only for assets above the threshold", :aggregate_failures do
        within "#screener_results" do
          expect(page).to have_text(stock_a.symbol)
          expect(page).to have_no_text(stock_b.symbol)
        end
      end

      it "has no severe JS console errors" do
        logs = page.driver.browser.logs.get(:browser)
        severe = logs.select { |l| l.level == "SEVERE" && l.message.exclude?("nonce-") }
        expect(severe).to be_empty
      end
    end

    it "colours the heading the matches are sorted by, and no other", :aggregate_failures do
      visit screeners_path(indicator_kind: "rsi", period: 14, output: "value", comparator: "is_above", threshold: 1, sort: "value")
      expect(page).to have_css(".sort-link", count: 4)
      sorted, others = page.evaluate_script(<<~JS)
        [".sort-link--active", ".sort-link:not(.sort-link--active)"].map((links) =>
          [...document.querySelectorAll(links)].map((link) => getComputedStyle(link).color))
      JS

      expect(sorted.size).to eq(1)
      expect(others.uniq.size).to eq(1)
      expect(others).not_to include(sorted.first)
    end

    describe "scanning after a series was picked, then the fixed value chosen" do
      before do
        select I18n.t("assets.show.rsi.title"), from: "indicator_kind"
        select "is above", from: "comparator"
        choose I18n.t("alerts.form.another_series")
        select I18n.t("assets.show.sma.title"), from: "compare_kind"
        choose I18n.t("alerts.form.fixed_value")
        fill_in "threshold", with: "1"
        click_button I18n.t("screener.form.scan")
      end

      it "scans the fixed value alone", :aggregate_failures do
        within "#screener_results" do
          expect(page).to have_text(stock_a.symbol)
          expect(page).to have_no_text(stock_b.symbol)
          sort_link = find_link(I18n.t("screener.results.table.symbol"))[:href]
          expect(sort_link).to include("threshold=1")
          expect(sort_link).not_to include("compare_")
        end
      end
    end

    describe "scanning on an indicator that was not reachable before" do
      before do
        select I18n.t("assets.show.donchian_channels.title"), from: "indicator_kind"
        select "10", from: "period"
        select I18n.t("alerts.metrics.band_upper"), from: "output"
        select I18n.t("alerts.comparators.is_below"), from: "comparator"
        fill_in "threshold", with: "165"
        click_button I18n.t("screener.form.scan")
      end

      it "matches by the chosen output", :aggregate_failures do
        within "#screener_results" do
          expect(page).to have_text(stock_a.symbol)
          expect(page).to have_no_text(stock_b.symbol)
        end
      end
    end
  end

  describe "non-USD asset in the results" do
    let!(:stock_eur) { create(:stock, currency: "EUR", name: "Original EUR Co", custom_name: "Renamed EUR Co") }

    before do
      seed_asset_values(stock_eur, (0..19).map { |i| (25 - i).days.ago.to_date }) do |_date, i|
        { close: 100.0 + (i * 3.0) }
      end
      stock_eur.update!(current_price: 123.456)

      login_as(pro_user, scope: :user)
      visit screeners_path
      select I18n.t("assets.show.rsi.title"), from: "indicator_kind"
      select "is above", from: "comparator"
      fill_in "threshold", with: "1"
      click_button I18n.t("screener.form.scan")
    end

    it "shows the price formatted in the asset currency" do
      within "#screener_results" do
        expect(page).to have_text("€123.46")
      end
    end

    it "shows the display name and a category-coloured badge", :aggregate_failures do
      within "#screener_results" do
        expect(page).to have_text("Renamed EUR Co")
        expect(page).to have_no_text("Original EUR Co")
        expect(page).to have_css("td .badge.badge-stock")
      end
    end
  end

  describe "free user" do
    before do
      login_as(free_user, scope: :user)
      visit screeners_path
    end

    it "shows the screener form with the remaining scans counter", :aggregate_failures do
      expect(page).to have_css("select[name='indicator_kind']")
      expect(page).to have_button(I18n.t("screener.form.scan"))
      expect(page).to have_text(I18n.t("screener.scans_remaining", count: 5))
    end

    describe "when the daily limit is reached" do
      before do
        5.times { create(:screener_usage, user: free_user, scan_date: Date.current) }
        visit screeners_path
      end

      it "disables the scan button and shows zero scans remaining", :aggregate_failures do
        expect(page).to have_button(I18n.t("screener.form.scan"), disabled: true)
        expect(page).to have_text(I18n.t("screener.scans_remaining", count: 0))

        visit screeners_path(locale: :fr)
        expect(page).to have_text("Aucun scan gratuit restant aujourd'hui")
      end
    end
  end

  describe "guest visitor" do
    before { visit screeners_path }

    it "shows the signup CTA instead of the screener form", :aggregate_failures do
      expect(page).to have_text(I18n.t("gates.screener_signup"))
      expect(page).to have_no_css("select[name='indicator_kind']")
    end
  end
end
