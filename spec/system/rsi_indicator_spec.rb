# frozen_string_literal: true

require "rails_helper"

RSpec.describe "RSI indicator gating", type: :system do
  before { driven_by(:rack_test) }

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  before do
    create(:stock_value, asset: stock, date: 3.days.ago.to_date, close: 150.0, open: 149.0, high: 151.0, low: 148.0)
    create(:stock_value, asset: stock, date: 2.days.ago.to_date, close: 155.0, open: 154.0, high: 156.0, low: 153.0)
    create(:stock_value, asset: stock, date: 1.day.ago.to_date, close: 160.0, open: 159.0, high: 161.0, low: 158.0)
  end

  def visit_rsi_indicator
    visit indicator_instrument_path(symbol: stock.symbol, kind: :rsi)
  end

  context "as a guest" do
    it "shows the RSI sign-up teaser" do
      visit_rsi_indicator

      expect(page).to have_text(I18n.t("gates.rsi_teaser"))
    end

    it "does not show any RSI period checkboxes" do
      visit_rsi_indicator

      expect(page).not_to have_field("rsi_periods[]")
    end
  end

  context "as a free user" do
    let(:free_user) { create(:user, confirmed_at: Time.current) }

    before { login_as(free_user, scope: :user) }

    it "shows only the RSI 14 period checkbox" do
      visit_rsi_indicator

      expect(page).to have_field("rsi_periods[]", with: "14")
      expect(page).not_to have_field("rsi_periods[]", with: "9")
      expect(page).not_to have_field("rsi_periods[]", with: "21")
      expect(page).not_to have_field("rsi_periods[]", with: "25")
    end

    it "shows an upgrade prompt" do
      visit_rsi_indicator

      expect(page).to have_text(I18n.t("gates.rsi_upgrade"))
      expect(page).to have_link(I18n.t("gates.upgrade_link"))
    end
  end

  context "as a pro user" do
    let(:pro_user) { create(:user, :pro, confirmed_at: Time.current) }

    before { login_as(pro_user, scope: :user) }

    it "shows all four RSI period checkboxes" do
      visit_rsi_indicator

      [9, 14, 21, 25].each do |period|
        expect(page).to have_field("rsi_periods[]", with: period.to_s)
      end
    end

    it "does not show the upgrade prompt" do
      visit_rsi_indicator

      expect(page).not_to have_text(I18n.t("gates.rsi_upgrade"))
    end
  end
end
