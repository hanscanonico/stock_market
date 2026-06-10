# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Plan-gated asset features", type: :system do
  before { driven_by(:rack_test) }

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let!(:comparison_stock) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.", currency: "USD") }

  before do
    create(:stock_value, asset: stock, date: 3.days.ago.to_date, close: 150.0, open: 149.0, high: 151.0, low: 148.0)
    create(:stock_value, asset: stock, date: 2.days.ago.to_date, close: 155.0, open: 154.0, high: 156.0, low: 153.0)
    create(:stock_value, asset: stock, date: 1.day.ago.to_date, close: 160.0, open: 159.0, high: 161.0, low: 158.0)
  end

  context "as a guest" do
    it "shows full history quick-select buttons" do
      visit instrument_path(symbol: stock.symbol)

      expect(page).to have_button("1Y")
      expect(page).to have_button("2Y")
      expect(page).to have_button("5Y")
      expect(page).to have_button("All")
    end

    it "does not show the history-limited notice" do
      visit instrument_path(symbol: stock.symbol)

      expect(page).not_to have_text(I18n.t("gates.history_limited"))
    end

    it "shows the comparison selector" do
      visit instrument_path(symbol: stock.symbol)

      expect(page).to have_select(:compare_with)
    end

    context "with FX pairs available" do
      it "shows the currency selector" do
        fx_pair = create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD")
        [3, 2, 1].each do |n|
          create(:stock_value, asset: fx_pair, date: n.days.ago.to_date,
                               close: 1.1, open: 1.1, high: 1.11, low: 1.09)
        end

        visit instrument_path(symbol: stock.symbol)

        expect(page).to have_select(:display_currency)
      end
    end
  end

  context "as a free user" do
    let(:free_user) { create(:user, confirmed_at: Time.current) }

    before { login_as(free_user, scope: :user) }

    it "shows full history quick-select buttons" do
      visit instrument_path(symbol: stock.symbol)

      expect(page).to have_button("1Y")
      expect(page).to have_button("2Y")
      expect(page).to have_button("5Y")
      expect(page).to have_button("All")
    end

    it "does not show the history-limited notice" do
      visit instrument_path(symbol: stock.symbol)

      expect(page).not_to have_text(I18n.t("gates.history_limited"))
    end

    it "shows the comparison selector" do
      visit instrument_path(symbol: stock.symbol)

      expect(page).to have_select(:compare_with)
    end

    it "shows the currency selector" do
      fx_pair = create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD")
      [3, 2, 1].each do |n|
        create(:stock_value, asset: fx_pair, date: n.days.ago.to_date,
                             close: 1.1, open: 1.1, high: 1.11, low: 1.09)
      end

      visit instrument_path(symbol: stock.symbol)

      expect(page).to have_select(:display_currency)
    end
  end

  context "as a pro user" do
    let(:pro_user) { create(:user, :pro, confirmed_at: Time.current) }

    before { login_as(pro_user, scope: :user) }

    it "shows the currency selector with FX pairs available" do
      eur_pair = create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD")
      [3, 2, 1].each do |n|
        create(:stock_value, asset: eur_pair, date: n.days.ago.to_date,
                             close: 1.1, open: 1.1, high: 1.11, low: 1.09)
      end

      visit instrument_path(symbol: stock.symbol)

      expect(page).to have_select(:display_currency)
    end

    it "shows full history quick-select buttons" do
      visit instrument_path(symbol: stock.symbol)

      expect(page).to have_button("5Y")
      expect(page).to have_button("All")
    end

    it "shows the comparison selector" do
      visit instrument_path(symbol: stock.symbol)

      expect(page).to have_select(:compare_with)
    end
  end
end
