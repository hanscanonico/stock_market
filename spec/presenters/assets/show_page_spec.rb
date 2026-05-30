# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::ShowPage do
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let!(:value1) { create(:stock_value, asset: stock, date: 3.days.ago, close: 150.0) }
  let!(:value2) { create(:stock_value, asset: stock, date: 2.days.ago, close: 151.0) }
  let!(:value3) { create(:stock_value, asset: stock, date: 1.day.ago,  close: 152.0) }

  let(:guest_ability)   { Ability.new(nil) }
  let(:free_user)       { create(:user) }
  let(:free_ability)    { Ability.new(free_user) }
  let(:pro_user)        { create(:user, :pro) }
  let(:pro_ability)     { Ability.new(pro_user) }

  def build(ability: free_ability, **params)
    described_class.build(
      params: ActionController::Parameters.new({ symbol: stock.symbol }.merge(params)).permit!,
      ability: ability
    )
  end

  describe "presenter attributes" do
    it "returns an Assets::ShowPage instance" do
      expect(build).to be_a(Assets::ShowPage)
    end

    it "exposes asset" do
      expect(build.asset).to eq(stock)
    end

    it "exposes asset_values" do
      expect(build.asset_values).to contain_exactly(value1, value2, value3)
    end

    it "exposes assets excluding the current stock" do
      other = create(:stock, symbol: "MSFT")
      presenter = build
      expect(presenter.assets).to include(other)
      expect(presenter.assets).not_to include(stock)
    end

    context "with multiple values" do
      it "exposes price_stats" do
        presenter = build
        expect(presenter.price_stats).to be_present
        expect(presenter.price_stats[:first_price]).to eq(150.0)
        expect(presenter.price_stats[:last_price]).to eq(152.0)
      end
    end

    context "with only one value" do
      it "exposes nil price_stats" do
        single = create(:stock)
        create(:stock_value, asset: single, date: Date.current, close: 99.0)
        presenter = described_class.build(
          params: ActionController::Parameters.new(symbol: single.symbol).permit!,
          ability: free_ability
        )
        expect(presenter.price_stats).to be_nil
      end
    end

    it "exposes returns_strip as an array" do
      expect(build.returns_strip).to be_an(Array)
    end

    it "exposes chart_data with one dataset" do
      expect(build.chart_data[:datasets].length).to eq(1)
    end

    it "exposes chart_options with the stock title" do
      title = build.chart_options[:plugins][:title][:text]
      expect(title).to eq("AAPL Price Chart")
    end
  end

  describe "date filtering" do
    it "filters asset_values by start_date and end_date" do
      presenter = build(start_date: 2.days.ago.to_date.to_s, end_date: Date.current.to_s)
      expect(presenter.asset_values).to contain_exactly(value2, value3)
    end

    it "exposes start_date and end_date" do
      presenter = build(start_date: "2025-01-01", end_date: "2025-12-31")
      expect(presenter.start_date).to eq(Date.parse("2025-01-01"))
      expect(presenter.end_date).to eq(Date.parse("2025-12-31"))
    end

    it "ignores invalid date strings" do
      presenter = build(start_date: "not-a-date")
      expect(presenter.start_date).to be_nil
    end
  end

  describe "gate_history" do
    context "as a guest (no ability to view full history)" do
      context "with no start_date param" do
        it "forces start_date to 1 year ago" do
          expect(build(ability: guest_ability).start_date).to eq(1.year.ago.to_date)
        end
      end

      context "with a start_date earlier than 1 year ago" do
        it "clamps start_date to 1 year ago" do
          expect(build(start_date: 3.years.ago.to_date.to_s, ability: guest_ability).start_date).to eq(1.year.ago.to_date)
        end
      end

      it "sets history_limited" do
        expect(build(ability: guest_ability).history_limited).to be true
      end
    end

    context "as a free user (can view full history)" do
      it "does not gate the start_date" do
        expect(build(start_date: 5.years.ago.to_date.to_s, ability: free_ability).start_date).to eq(5.years.ago.to_date)
      end

      it "does not set history_limited" do
        expect(build(ability: free_ability).history_limited).to be_nil
      end
    end
  end

  describe "gate_comparison" do
    let(:other) { create(:stock, symbol: "MSFT") }

    before do
      create(:stock_value, asset: other, date: 2.days.ago, close: 300.0)
      create(:stock_value, asset: other, date: 1.day.ago,  close: 301.0)
    end

    context "as a guest (cannot compare)" do
      it "skips comparison data" do
        presenter = build(compare_with: other.symbol, ability: guest_ability)
        expect(presenter.comparison_asset).to be_nil
      end
    end

    context "as a free user (can compare)" do
      it "loads the comparison asset" do
        expect(build(compare_with: other.symbol, ability: free_ability).comparison_asset).to eq(other)
      end

      it "loads comparison_asset_values" do
        expect(build(compare_with: other.symbol, ability: free_ability).comparison_asset_values.count).to eq(2)
      end

      it "includes comparison symbol in chart title" do
        title = build(compare_with: other.symbol, ability: free_ability).chart_options[:plugins][:title][:text]
        expect(title).to eq("AAPL Price Chart vs MSFT")
      end

      context "with an unknown compare_with symbol" do
        it "returns nil comparison_asset" do
          expect(build(compare_with: "UNKNOWN", ability: free_ability).comparison_asset).to be_nil
        end
      end
    end
  end

  describe "gate_currency" do
    let(:fx_pair) do
      create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
    end

    before do
      (1..3).each do |i|
        create(:stock_value, asset: fx_pair, date: i.days.ago.to_date,
                             close: 1.1, open: 1.09, high: 1.11, low: 1.08)
      end
    end

    context "as a free user (cannot select currency)" do
      it "clears display_currency" do
        expect(build(display_currency: "EUR", ability: free_ability).display_currency).to be_nil
      end

      it "clears available_currencies" do
        expect(build(ability: free_ability).available_currencies).to eq([])
      end

      it "converts values in native currency despite a display_currency param" do
        presenter = build(display_currency: "EUR", ability: free_ability)
        native_prices = [value1.close, value2.close, value3.close]
        expect(presenter.converted_asset_values.map(&:close)).to eq(native_prices)
      end
    end

    context "as a pro user (can select currency)" do
      it "uses the requested display_currency" do
        expect(build(display_currency: "EUR", ability: pro_ability).display_currency).to eq("EUR")
      end

      it "populates available_currencies" do
        expect(build(ability: pro_ability).available_currencies).to include("USD", "EUR")
      end
    end
  end
end
