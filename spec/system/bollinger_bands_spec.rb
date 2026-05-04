# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Bollinger Bands indicator gating", type: :system do
  before do
    driven_by(:rack_test)
    create(:stock_value, asset: stock, date: 3.days.ago.to_date, close: 150.0, open: 149.0, high: 151.0, low: 148.0)
    create(:stock_value, asset: stock, date: 2.days.ago.to_date, close: 155.0, open: 154.0, high: 156.0, low: 153.0)
    create(:stock_value, asset: stock, date: 1.day.ago.to_date, close: 160.0, open: 159.0, high: 161.0, low: 158.0)
  end

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  def visit_bb_indicator
    visit indicator_instrument_path(symbol: stock.symbol, kind: :bollinger_bands)
  end

  context "as a guest" do
    it "shows the Bollinger Bands sign-up teaser" do
      visit_bb_indicator

      expect(page).to have_text(I18n.t("gates.bollinger_bands_teaser"))
    end

    it "does not show any Bollinger Bands period checkboxes" do
      visit_bb_indicator

      expect(page).not_to have_field("bollinger_bands_periods[]")
    end
  end

  context "as a free user" do
    let(:free_user) { create(:user, confirmed_at: Time.current) }

    before { login_as(free_user, scope: :user) }

    it "shows only the BB 20 period checkbox" do
      visit_bb_indicator

      expect(page).to have_field("bollinger_bands_periods[]", with: "20")
      expect(page).not_to have_field("bollinger_bands_periods[]", with: "10")
      expect(page).not_to have_field("bollinger_bands_periods[]", with: "50")
    end

    it "shows an upgrade prompt" do
      visit_bb_indicator

      expect(page).to have_text(I18n.t("gates.bollinger_bands_upgrade"))
      expect(page).to have_link(I18n.t("gates.upgrade_link"))
    end
  end

  context "as a pro user" do
    let(:pro_user) { create(:user, :pro, confirmed_at: Time.current) }

    before { login_as(pro_user, scope: :user) }

    it "shows all three BB period checkboxes" do
      visit_bb_indicator

      [10, 20, 50].each do |period|
        expect(page).to have_field("bollinger_bands_periods[]", with: period.to_s)
      end
    end

    it "does not show the upgrade prompt" do
      visit_bb_indicator

      expect(page).not_to have_text(I18n.t("gates.bollinger_bands_upgrade"))
    end

    context "with enough data points for BB(10)" do
      before do
        (4..12).each do |n|
          create(:stock_value, asset: stock, date: n.days.ago.to_date,
                               close: 150.0 + n, open: 149.0 + n, high: 151.0 + n, low: 148.0 + n)
        end
      end

      it "renders the controls panel without error" do
        visit indicator_instrument_path(symbol: stock.symbol, kind: :bollinger_bands,
                                        bollinger_bands_periods: [10])

        expect(page).to have_css(".bollinger_bands-controls")
      end
    end
  end
end
