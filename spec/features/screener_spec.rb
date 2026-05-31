# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset Screener", type: :feature, js: true do
  let(:pro_user) { create(:user, :pro) }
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

    login_as(pro_user, scope: :user)
    visit screeners_path
  end

  it "shows the screener form for pro users" do
    expect(page).to have_selector("select[name='indicator_kind']")
    expect(page).to have_button(I18n.t("screener.form.scan"))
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
      severe = logs.select { |l| l.level == "SEVERE" && !l.message.include?("nonce-") }
      expect(severe).to be_empty
    end
  end

  describe "free user gate" do
    let(:free_user) { create(:user) }

    before do
      logout
      login_as(free_user, scope: :user)
      visit screeners_path
    end

    it "shows the upgrade gate notice" do
      expect(page).to have_content(I18n.t("gates.screener"))
    end

    it "does not show the screener form" do
      expect(page).not_to have_selector("select[name='indicator_kind']")
    end
  end
end
