# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetsController, type: :controller do
  describe "GET #chart" do
    let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
    let(:comparison_asset) { create(:stock, symbol: "MSFT", name: "Microsoft Corporation", currency: "USD") }
    let(:dates) { [3.years.ago.to_date, 2.days.ago.to_date, 1.day.ago.to_date] }
    let(:restricted_ability) do
      Ability.new(nil).tap do |ability|
        ability.cannot :view_full_history, :asset
        ability.cannot :compare_chart, :asset
        ability.cannot :select_currency, :asset
      end
    end

    before do
      seed_asset_values(stock, dates) { |_date, i| { close: 150.0 + i } }
      seed_asset_values(comparison_asset, dates) { |_date, i| { close: 300.0 + i } }
      fx_pair = create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
      seed_asset_values(fx_pair, dates) { { close: 2.0 } }
      allow(controller).to receive(:current_ability).and_return(restricted_ability)
    end

    def chart_json
      response.parsed_body.deep_symbolize_keys
    end

    context "with an ability that cannot read full history, compare or switch currency" do
      it "serves exactly the series the page builds under the same ability" do
        params = { symbol: stock.symbol, start_date: 5.years.ago.to_date.iso8601 }
        page_series = Assets::ShowPage.build(params: ActionController::Parameters.new(params).permit(*params.keys),
                                             ability: restricted_ability).chart_data

        get :chart, params: params

        expect(chart_json).to eq(JSON.parse(page_series.to_json, symbolize_names: true))
      end

      it "ignores the comparison asset" do
        get :chart, params: { symbol: stock.symbol, compare_with: comparison_asset.symbol }

        expect(chart_json[:datasets].pluck(:label)).to eq(["Apple Inc."])
      end

      it "keeps the native currency" do
        get :chart, params: { symbol: stock.symbol, display_currency: "EUR" }

        expect(chart_json[:datasets].first[:data]).to eq(%w[150.0 151.0 152.0])
      end
    end
  end
end
