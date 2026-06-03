# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset Screener", type: :feature, js: true do
  let(:pro_user) { create(:user, :pro) }
  let(:free_user) { create(:user) }
  let!(:stock_a) { create(:stock) }
  let!(:stock_b) { create(:stock) }

  before do
    # Give stock_a a strong uptrend so RSI > 50
    20.times do |i|
      create(:stock_value, asset: stock_a, date: (25 - i).days.ago, close: 100.0 + (i * 3.0))
    end

    # Give stock_b a downtrend so RSI < 50
    20.times do |i|
      create(:stock_value, asset: stock_b, date: (25 - i).days.ago, close: 200.0 - (i * 3.0))
    end
  end

  describe "pro user" do
    before do
      login_as(pro_user, scope: :user)
      visit screeners_path
    end

    it "shows the screener form" do
      expect(page).to have_selector("select[name='indicator_kind']")
      expect(page).to have_button(I18n.t("screener.form.scan"))
    end

    it "does not show a free scan counter" do
      expect(page).not_to have_content("free scan")
    end

    describe "running a scan" do
      before do
        select "RSI", from: "indicator_kind"
        select "is above", from: "comparator"
        fill_in "threshold", with: "1"
        click_button I18n.t("screener.form.scan")
      end

      it "shows results in the turbo frame" do
        within "#screener_results" do
          expect(page).to have_content(stock_a.symbol)
        end
      end

      it "does not show assets below the threshold" do
        within "#screener_results" do
          expect(page).not_to have_content(stock_b.symbol)
        end
      end

      it "has no severe JS console errors" do
        logs = page.driver.browser.logs.get(:browser)
        severe = logs.select { |l| l.level == "SEVERE" && l.message.exclude?("nonce-") }
        expect(severe).to be_empty
      end
    end
  end

  describe "free user" do
    before do
      login_as(free_user, scope: :user)
      visit screeners_path
    end

    it "shows the screener form" do
      expect(page).to have_selector("select[name='indicator_kind']")
      expect(page).to have_button(I18n.t("screener.form.scan"))
    end

    it "shows the remaining scans counter" do
      expect(page).to have_content(I18n.t("screener.scans_remaining", count: 5))
    end

    describe "when the daily limit is reached" do
      before do
        5.times { create(:screener_usage, user: free_user, scan_date: Date.current) }
        visit screeners_path
      end

      it "disables the scan button" do
        expect(page).to have_button(I18n.t("screener.form.scan"), disabled: true)
      end

      it "shows zero scans remaining" do
        expect(page).to have_content(I18n.t("screener.scans_remaining", count: 0))
      end
    end
  end

  describe "guest visitor" do
    before { visit screeners_path }

    it "shows the signup CTA" do
      expect(page).to have_content(I18n.t("gates.screener_signup"))
    end

    it "does not show the screener form" do
      expect(page).not_to have_selector("select[name='indicator_kind']")
    end
  end
end
