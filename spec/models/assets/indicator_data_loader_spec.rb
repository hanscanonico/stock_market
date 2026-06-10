# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::IndicatorDataLoader do
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let!(:values) do
    (1..5).map { |i| create(:stock_value, asset: stock, date: i.days.ago, close: 100.0 + i) }
  end

  let(:guest_ability) { Ability.new(nil) }
  let(:free_user)     { create(:user) }
  let(:free_ability)  { Ability.new(free_user) }
  let(:pro_user)      { create(:user, :pro) }
  let(:pro_ability)   { Ability.new(pro_user) }

  def load(ability: free_ability, **params)
    described_class.call(
      params: ActionController::Parameters.new({ symbol: stock.symbol }.merge(params)).permit!,
      ability: ability
    )
  end

  describe "result fields" do
    it "returns an Assets::IndicatorDataLoader::Result" do
      expect(load).to be_a(Assets::IndicatorDataLoader::Result)
    end

    it "assigns asset" do
      expect(load.asset).to eq(stock)
    end

    it "assigns asset_values" do
      expect(load.asset_values.count).to eq(5)
    end

    it "assigns converted_asset_values" do
      expect(load.converted_asset_values).to be_present
    end
  end

  describe "gate_history" do
    context "as a guest" do
      it "does not gate the start_date" do
        result = load(start_date: 3.years.ago.to_date.to_s, ability: guest_ability)
        expect(result.start_date).to eq(3.years.ago.to_date)
      end
    end

    context "as a free user" do
      it "does not gate the start_date" do
        result = load(start_date: 3.years.ago.to_date.to_s, ability: free_ability)
        expect(result.start_date).to eq(3.years.ago.to_date)
      end
    end
  end

  describe "gate_comparison" do
    let(:other) { create(:stock, symbol: "MSFT") }

    context "as a guest" do
      it "loads comparison_asset" do
        result = load(compare_with: other.symbol, ability: guest_ability)
        expect(result.comparison_asset).to eq(other)
      end
    end

    context "as a free user" do
      it "loads comparison_asset" do
        result = load(compare_with: other.symbol, ability: free_ability)
        expect(result.comparison_asset).to eq(other)
      end
    end
  end

  describe "gate_currency" do
    let(:fx_pair) do
      create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
    end

    before do
      (1..5).each do |i|
        create(:stock_value, asset: fx_pair, date: i.days.ago.to_date,
                             close: 2.0, open: 2.0, high: 2.0, low: 2.0)
      end
    end

    context "as a free user (can select currency)" do
      it "uses the requested display_currency" do
        result = load(display_currency: "EUR", ability: free_ability)
        expect(result.display_currency).to eq("EUR")
      end

      it "converts values to the requested currency" do
        result = load(display_currency: "EUR", ability: free_ability)
        result.converted_asset_values.each do |v|
          original = values.find { |sv| sv.date == v.date }
          expect(v.close).to be_within(0.01).of(original.close / 2.0)
        end
      end
    end

    context "as a pro user (can select currency)" do
      it "uses the requested display_currency" do
        result = load(display_currency: "EUR", ability: pro_ability)
        expect(result.display_currency).to eq("EUR")
      end

      it "converts values to the requested currency" do
        result = load(display_currency: "EUR", ability: pro_ability)
        result.converted_asset_values.each do |v|
          original = values.find { |sv| sv.date == v.date }
          expect(v.close).to be_within(0.01).of(original.close / 2.0)
        end
      end
    end
  end
end
