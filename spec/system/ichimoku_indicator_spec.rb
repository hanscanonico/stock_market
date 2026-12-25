# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Ichimoku indicator gating" do
  before do
    driven_by(:rack_test)
    create(:stock_value, asset: stock, date: 3.days.ago.to_date, close: 150.0, open: 149.0, high: 151.0, low: 148.0)
    create(:stock_value, asset: stock, date: 2.days.ago.to_date, close: 155.0, open: 154.0, high: 156.0, low: 153.0)
    create(:stock_value, asset: stock, date: 1.day.ago.to_date, close: 160.0, open: 159.0, high: 161.0, low: 158.0)
  end

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  def visit_ichimoku_indicator
    visit indicator_instrument_path(symbol: stock.symbol, kind: :ichimoku)
  end

  context "as a guest" do
    it "shows the Ichimoku title" do
      visit instrument_path(symbol: stock.symbol, ichimoku_enabled: 1)

      expect(page).to have_css("#indicator_ichimoku h3", text: I18n.t("assets.show.ichimoku.title"))
    end

    it "shows param inputs for tenkan, kijun, and senkou_b" do
      visit_ichimoku_indicator

      expect(page).to have_field("ichimoku_params[tenkan]")
      expect(page).to have_field("ichimoku_params[kijun]")
      expect(page).to have_field("ichimoku_params[senkou_b]")
    end
  end

  context "as a free user" do
    let(:free_user) { create(:user, confirmed_at: Time.current) }

    before { login_as(free_user, scope: :user) }

    it "shows the Ichimoku title" do
      visit instrument_path(symbol: stock.symbol, ichimoku_enabled: 1)

      expect(page).to have_css("#indicator_ichimoku h3", text: I18n.t("assets.show.ichimoku.title"))
    end

    it "shows param inputs for tenkan, kijun, and senkou_b" do
      visit_ichimoku_indicator

      expect(page).to have_field("ichimoku_params[tenkan]")
      expect(page).to have_field("ichimoku_params[kijun]")
      expect(page).to have_field("ichimoku_params[senkou_b]")
    end

    it "shows default param values" do
      visit_ichimoku_indicator

      expect(page).to have_field("ichimoku_params[tenkan]", with: "9")
      expect(page).to have_field("ichimoku_params[kijun]", with: "26")
      expect(page).to have_field("ichimoku_params[senkou_b]", with: "52")
    end
  end

  context "as a pro user" do
    let(:pro_user) { create(:user, :pro, confirmed_at: Time.current) }

    before { login_as(pro_user, scope: :user) }

    it "shows the Ichimoku title" do
      visit instrument_path(symbol: stock.symbol, ichimoku_enabled: 1)

      expect(page).to have_css("#indicator_ichimoku h3", text: I18n.t("assets.show.ichimoku.title"))
    end

    it "shows param inputs" do
      visit_ichimoku_indicator

      expect(page).to have_field("ichimoku_params[tenkan]")
      expect(page).to have_field("ichimoku_params[kijun]")
      expect(page).to have_field("ichimoku_params[senkou_b]")
    end
  end
end
