# frozen_string_literal: true

require "rails_helper"

RSpec.describe StockShowPresenter do
  describe "#call" do
    let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
    let!(:stock_value1) { create(:stock_value, stock: stock, date: 2.days.ago, close: 100.0) }
    let!(:stock_value2) { create(:stock_value, stock: stock, date: 1.day.ago, close: 110.0) }

    context "with basic parameters" do
      let(:params) { { id: stock.id } }

      it "loads stock data" do
        presenter = described_class.new(params: params).call

        expect(presenter.stock).to eq(stock)
        expect(presenter.stock_values.count).to eq(2)
      end

      it "builds chart data" do
        presenter = described_class.new(params: params).call

        expect(presenter.chart_data).to be_present
        expect(presenter.chart_data[:labels]).to be_an(Array)
      end

      it "builds chart options" do
        presenter = described_class.new(params: params).call

        expect(presenter.chart_options).to be_present
      end

      it "builds price statistics" do
        presenter = described_class.new(params: params).call

        expect(presenter.price_stats).to be_present
        expect(presenter.price_stats[:first_price]).to eq(100.0)
        expect(presenter.price_stats[:last_price]).to eq(110.0)
      end

      it "loads available comparison stocks" do
        other_stock = create(:stock, symbol: "GOOGL")
        presenter = described_class.new(params: params).call

        expect(presenter.stocks).to include(other_stock)
        expect(presenter.stocks).not_to include(stock)
      end
    end

    context "with date range parameters" do
      let(:params) do
        {
          id: stock.id,
          start_date: 3.days.ago.to_date.to_s,
          end_date: Date.current.to_s
        }
      end

      it "applies date filters" do
        presenter = described_class.new(params: params).call

        expect(presenter.start_date).to eq(3.days.ago.to_date)
        expect(presenter.end_date).to eq(Date.current)
      end
    end

    context "with comparison stock" do
      let(:comparison_stock) { create(:stock, symbol: "GOOGL", name: "Alphabet Inc.") }
      let!(:comparison_value1) { create(:stock_value, stock: comparison_stock, date: 2.days.ago, close: 200.0) }
      let!(:comparison_value2) { create(:stock_value, stock: comparison_stock, date: 1.day.ago, close: 220.0) }

      let(:params) { { id: stock.id, compare_with: comparison_stock.id } }

      it "loads comparison stock data" do
        presenter = described_class.new(params: params).call

        expect(presenter.comparison_stock).to eq(comparison_stock)
        expect(presenter.comparison_stock_values.count).to eq(2)
      end

      it "builds comparison statistics" do
        presenter = described_class.new(params: params).call

        expect(presenter.comparison_stats).to be_present
        expect(presenter.comparison_stats[:main]).to be_present
        expect(presenter.comparison_stats[:comparison]).to be_present
      end
    end

    context "without comparison stock" do
      let(:params) { { id: stock.id } }

      it "does not build comparison stats" do
        presenter = described_class.new(params: params).call

        expect(presenter.comparison_stock).to be_nil
        expect(presenter.comparison_stats).to be_nil
      end
    end
  end
end
