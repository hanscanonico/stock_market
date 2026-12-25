# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Plan-gated asset features" do
  before do
    driven_by(:rack_test)
    create(:stock_value, asset: stock, date: 3.days.ago.to_date, close: 150.0, open: 149.0, high: 151.0, low: 148.0)
    create(:stock_value, asset: stock, date: 2.days.ago.to_date, close: 155.0, open: 154.0, high: 156.0, low: 153.0)
    create(:stock_value, asset: stock, date: 1.day.ago.to_date, close: 160.0, open: 159.0, high: 161.0, low: 158.0)
  end

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let!(:comparison_stock) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.", currency: "USD") }

  shared_examples "a chart of the full history" do
    it "goes back to the first price" do
      create(:stock_value, asset: stock, date: 40.years.ago.to_date, close: 1.0, open: 1.0, high: 1.0, low: 1.0)
      visit instrument_path(symbol: stock.symbol, range: "all")

      expect(page).to have_css("#chart_caption", text: "From $1.00")
    end
  end

  context "as a guest" do
    it_behaves_like "a chart of the full history"

    it "shows the comparison selector" do
      visit instrument_path(symbol: stock.symbol)
      open_chart_settings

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
        open_chart_settings

        expect(page).to have_select(:display_currency)
      end
    end
  end

  context "as a free user" do
    let(:free_user) { create(:user, confirmed_at: Time.current) }

    before { login_as(free_user, scope: :user) }

    it_behaves_like "a chart of the full history"

    it "shows the comparison selector" do
      visit instrument_path(symbol: stock.symbol)
      open_chart_settings

      expect(page).to have_select(:compare_with)
    end

    it "shows the currency selector" do
      fx_pair = create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD")
      [3, 2, 1].each do |n|
        create(:stock_value, asset: fx_pair, date: n.days.ago.to_date,
                             close: 1.1, open: 1.1, high: 1.11, low: 1.09)
      end

      visit instrument_path(symbol: stock.symbol)
      open_chart_settings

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
      open_chart_settings

      expect(page).to have_select(:display_currency)
    end

    it_behaves_like "a chart of the full history"

    it "shows the comparison selector" do
      visit instrument_path(symbol: stock.symbol)
      open_chart_settings

      expect(page).to have_select(:compare_with)
    end
  end
end
