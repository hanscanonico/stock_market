# frozen_string_literal: true

require "rails_helper"

RSpec.describe Investments::PortfolioCalculatorService do
  describe ".call" do
    context "with no holdings" do
      it "returns zeroed summary" do
        result = Investments::PortfolioCalculatorService.call(holdings: [])
        expect(result[:total_invested]).to eq(0)
        expect(result[:current_value]).to eq(0)
        expect(result[:gain_loss]).to eq(0)
        expect(result[:gain_loss_percent]).to eq(0)
        expect(result[:holdings_count]).to eq(0)
        expect(result[:allocation_by_category]).to eq({})
        expect(result[:allocation_chart_data][:labels]).to be_empty
      end
    end

    context "with holdings" do
      let(:stock) { create(:stock) }
      let(:crypto) { create(:crypto) }

      before do
        allow(stock).to receive(:current_price).and_return(150)
        allow(stock).to receive(:category).and_return("stock")
        allow(crypto).to receive(:current_price).and_return(200)
        allow(crypto).to receive(:category).and_return("crypto")
      end

      let(:holding1) do
        h = build(:holding, asset: stock, shares: 10, average_price: 100)
        allow(h).to receive(:asset).and_return(stock)
        h
      end

      let(:holding2) do
        h = build(:holding, :crypto, asset: crypto, shares: 5, average_price: 100)
        allow(h).to receive(:asset).and_return(crypto)
        h
      end

      subject(:result) { Investments::PortfolioCalculatorService.call(holdings: [holding1, holding2]) }

      it "calculates total_invested correctly" do
        expect(result[:total_invested]).to eq(1500) # 10*100 + 5*100
      end

      it "calculates current_value correctly" do
        expect(result[:current_value]).to eq(2500) # 10*150 + 5*200
      end

      it "calculates gain_loss correctly" do
        expect(result[:gain_loss]).to eq(1000)
      end

      it "calculates gain_loss_percent correctly" do
        expect(result[:gain_loss_percent]).to be_within(0.01).of(66.67)
      end

      it "returns correct holdings_count" do
        expect(result[:holdings_count]).to eq(2)
      end

      it "groups allocation by category" do
        alloc = result[:allocation_by_category]
        expect(alloc["stock"]).to eq(1500)  # 10*150
        expect(alloc["crypto"]).to eq(1000) # 5*200
      end

      it "returns valid chart data structure" do
        chart = result[:allocation_chart_data]
        expect(chart[:labels]).to match_array(%w[stock crypto])
        expect(chart[:datasets].first[:data]).to all(be_a(Numeric))
        expect(chart[:datasets].first[:backgroundColor]).to all(be_a(String))
      end
    end

    context "with multi-currency holdings and rates" do
      let(:stock) { create(:stock) }
      let(:eur_stock) { create(:stock) }

      before do
        allow(stock).to receive(:current_price).and_return(100)
        allow(stock).to receive(:category).and_return("stock")
        allow(eur_stock).to receive(:current_price).and_return(200)
        allow(eur_stock).to receive(:category).and_return("stock")
      end

      let(:usd_holding) do
        h = build(:holding, asset: stock, shares: 10, average_price: 80, currency: "USD")
        allow(h).to receive(:asset).and_return(stock)
        h
      end

      let(:eur_holding) do
        h = build(:holding, asset: eur_stock, shares: 5, average_price: 100, currency: "EUR")
        allow(h).to receive(:asset).and_return(eur_stock)
        h
      end

      it "converts values using provided rates" do
        rates = { "USD" => 1.0, "EUR" => 1.1 } # 1 EUR = 1.1 USD
        result = Investments::PortfolioCalculatorService.call(
          holdings: [usd_holding, eur_holding],
          display_currency: "USD",
          rates: rates
        )
        # USD holding: 10*80=800 invested, 10*100=1000 current
        # EUR holding: 5*100=500 invested * 1.1 = 550, 5*200=1000 * 1.1 = 1100
        expect(result[:total_invested]).to be_within(0.01).of(1350)
        expect(result[:current_value]).to be_within(0.01).of(2100)
      end
    end

    context "when a holding's currency has no FX pair (nil rate)" do
      let(:stock) { create(:stock) }
      let(:holding) { create(:holding, asset: stock, shares: 10, average_price: 80, currency: "RUB") }

      before { stock.update!(current_price: 100) }

      it "uses 1.0 as the exchange rate" do
        allow(Rails.logger).to receive(:warn)
        rates = { "RUB" => nil }
        result = Investments::PortfolioCalculatorService.call(
          holdings: [holding],
          display_currency: "USD",
          rates: rates
        )
        expect(result[:total_invested]).to be_within(0.01).of(800)
        expect(result[:current_value]).to be_within(0.01).of(1000)
      end
    end

    context "when a holding has no current price" do
      let(:stock) { create(:stock) }

      before do
        allow(stock).to receive(:current_price).and_return(nil)
        allow(stock).to receive(:category).and_return("stock")
      end

      let(:holding) do
        h = build(:holding, asset: stock, shares: 10, average_price: 100)
        allow(h).to receive(:asset).and_return(stock)
        h
      end

      it "falls back to total_cost for current_value" do
        result = Investments::PortfolioCalculatorService.call(holdings: [holding])
        expect(result[:current_value]).to eq(1000)
        expect(result[:gain_loss]).to eq(0)
      end
    end
  end
end
