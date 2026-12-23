# frozen_string_literal: true

require "rails_helper"

RSpec.describe Investments::SimulationPage do
  let(:pro_ability) { Ability.new(create(:user, :pro)) }
  let(:free_ability) { Ability.new(create(:user)) }

  def build_page(ability: pro_ability, **params)
    described_class.build(params: ActionController::Parameters.new(params), ability: ability)
  end

  describe "parsed inputs" do
    it "coerces amount to a float and defaults frequency to monthly" do
      page = build_page(amount: "150.5")

      expect(page.amount).to eq(150.5)
      expect(page.frequency).to eq("monthly")
    end

    it "passes through a provided frequency" do
      expect(build_page(frequency: "yearly").frequency).to eq("yearly")
    end

    it "parses valid dates and returns nil for blank or invalid ones" do
      expect(build_page(start_date: "2025-01-01").start_date).to eq(Date.new(2025, 1, 1))
      expect(build_page(end_date: "2025-12-31").end_date).to eq(Date.new(2025, 12, 31))
      expect(build_page(start_date: "not-a-date").start_date).to be_nil
      expect(build_page(start_date: "").start_date).to be_nil
    end

    it "ends at the latest today", :aggregate_failures do
      expect(build_page(end_date: Date.tomorrow.to_s).end_date).to eq(Date.current)
      expect(build_page(end_date: Date.current.to_s).end_date).to eq(Date.current)
      expect(build_page(end_date: Date.yesterday.to_s).end_date).to eq(Date.yesterday)
    end
  end

  describe "#performing_simulation?" do
    it "is true only for a present symbol, amount, and start_date together" do
      expect(build_page(asset_symbol: "AAPL", amount: "100", start_date: "2025-01-01").performing_simulation?).to be true
      expect(build_page(asset_symbol: "AAPL", amount: "100").performing_simulation?).to be false
      expect(build_page.performing_simulation?).to be false
    end
  end

  describe "#comparison_asset_symbol" do
    it "exposes the comparison symbol for a pro user" do
      page = build_page(ability: pro_ability, comparison_asset_symbol: "MSFT")
      expect(page.comparison_asset_symbol).to eq("MSFT")
    end

    it "exposes the comparison symbol for a free user" do
      page = build_page(ability: free_ability, comparison_asset_symbol: "MSFT")
      expect(page.comparison_asset_symbol).to eq("MSFT")
    end
  end

  describe "assets nobody can buy" do
    let(:stock) { create(:stock, symbol: "AAPL") }
    let(:plan) { { amount: "100", start_date: "2026-01-01" } }

    before { [stock, create(:interest_rate, symbol: "^TNX"), create(:index, symbol: "^VIX"), create(:index, symbol: "^GSPC")].each { |asset| create(:stock_value, asset: asset, date: Date.new(2026, 1, 2)) } }

    it "are left out of the lists", :aggregate_failures do
      expect(build_page.assets.map(&:symbol)).to contain_exactly("AAPL", "^GSPC")
      expect(build_page.categories).to eq(%w[stock crypto index foreign_exchange commodity etf])
    end

    it "give an error in place of a result, on either side", :aggregate_failures do
      rate = build_page(**plan, asset_symbol: "^TNX", comparison_asset_symbol: "AAPL")
      volatility = build_page(**plan, asset_symbol: "AAPL", comparison_asset_symbol: "^VIX")

      expect([rate.result, rate.simulation_error, rate.unbuyable_asset.symbol]).to eq([nil, :rate, "^TNX"])
      expect([volatility.result, volatility.simulation_error, volatility.unbuyable_asset.symbol]).to eq([nil, :not_buyable, "^VIX"])
      expect(build_page(**plan, asset_symbol: "AAPL", comparison_asset_symbol: "^GSPC").simulation_error).to be_nil
    end
  end

  describe "the unit of the amounts" do
    let(:french) { create(:stock, symbol: "MC.PA", name: "Louis Vuitton", currency: "EUR") }
    let(:american) { create(:stock, symbol: "AAPL", name: "Apple", currency: "USD") }

    before { [french, american].each { |asset| create(:stock_value, asset: asset, date: Date.new(2026, 1, 2)) } }

    def options_for(asset, compared_with = nil)
      build_page(asset_symbol: asset.symbol, comparison_asset_symbol: compared_with&.symbol, amount: "100", start_date: "2026-01-01").chart_options
    end

    def axis_of(...) = options_for(...).dig(:scales, :y, :title, :text)

    def title_of(...) = options_for(...).dig(:plugins, :title, :text)

    it "is the currency of the asset, or both", :aggregate_failures do
      expect(axis_of(american)).to eq("Amount ($)")
      expect(axis_of(french)).to eq("Amount (€)")
      expect(axis_of(french, american)).to eq("Amount (€ / $)")
      expect(axis_of(american, create(:stock, symbol: "NEW", currency: "EUR"))).to eq("Amount ($)")
    end

    it "comes with every figure, unless there are two", :aggregate_failures do
      formats = [options_for(french), options_for(french, american)].map { |options| options.dig(:scales, :y, :ticks, :format) }

      expect(formats).to match([include(style: "currency", currency: "EUR"), {}])
    end

    it "stands under a title in the language of the page, naming the assets drawn", :aggregate_failures do
      expect(title_of(french, american)).to eq("Investment Growth Over Time - Louis Vuitton vs Apple")
      expect(title_of(american, create(:stock, symbol: "NEW"))).to eq("Investment Growth Over Time")
      expect(I18n.with_locale(:fr) { title_of(french, american) }).to eq("Évolution de l'investissement - Louis Vuitton vs Apple")
    end
  end

  describe "#simulation_error" do
    let(:stock) { create(:stock, symbol: "ERR") }

    it "is nil for a page with no asset selected" do
      expect(build_page(amount: "100").simulation_error).to be_nil
    end

    it "is :no_amount for a missing or non-positive amount" do
      expect(build_page(asset_symbol: stock.symbol, start_date: "2025-01-01").simulation_error).to eq(:no_amount)
      expect(build_page(asset_symbol: stock.symbol, amount: "0", start_date: "2025-01-01").simulation_error)
        .to eq(:no_amount)
    end

    it "is :no_start_date for a missing start date" do
      expect(build_page(asset_symbol: stock.symbol, amount: "100").simulation_error).to eq(:no_start_date)
    end

    it "is :start_after_end for a start date after the end date" do
      page = build_page(asset_symbol: stock.symbol, amount: "100",
                        start_date: 1.month.ago.to_date.to_s, end_date: 2.months.ago.to_date.to_s)
      expect(page.simulation_error).to eq(:start_after_end)
    end

    it "is :no_data, not a wrong order, for a single day" do
      page = build_page(asset_symbol: stock.symbol, amount: "100", start_date: Date.current.to_s, end_date: Date.current.to_s)
      expect(page.simulation_error).to eq(:no_data)
    end

    it "is :start_in_future for a period that has yet to begin, with or without an end", :aggregate_failures do
      create(:stock_value, asset: stock, date: Date.yesterday, close: 100.0)
      [1.year.from_now.to_date.to_s, ""].each do |end_date|
        page = build_page(asset_symbol: stock.symbol, amount: "100", start_date: Date.tomorrow.to_s, end_date: end_date)
        expect(page.simulation_error).to eq(:start_in_future)
      end
    end

    it "is :no_data for an asset with no price history in the range" do
      page = build_page(asset_symbol: stock.symbol, amount: "100", start_date: 1.month.ago.to_date.to_s)
      expect(page.simulation_error).to eq(:no_data)
    end

    context "with price history only after the period" do
      before { create(:stock_value, asset: stock, date: Date.new(2024, 3, 1), close: 100.0) }

      it "is :no_data" do
        page = build_page(asset_symbol: stock.symbol, amount: "100", start_date: "2023-01-01", end_date: "2023-06-01")
        expect(page.simulation_error).to eq(:no_data)
      end
    end
  end

  describe "a comparison asset with no price in the period" do
    subject(:page) do
      build_page(asset_symbol: stock.symbol, comparison_asset_symbol: comparison.symbol, amount: "100",
                 start_date: "2024-03-01", end_date: "2024-04-15")
    end

    let(:stock) { create(:stock, symbol: "MAIN") }
    let(:comparison) { create(:stock, symbol: "LATE") }

    before do
      create(:stock_value, asset: stock, date: Date.new(2024, 3, 1), close: 100.0)
      create(:stock_value, asset: stock, date: Date.new(2024, 4, 15), close: 110.0)
      create(:stock_value, asset: comparison, date: Date.new(2024, 6, 3), close: 50.0)
    end

    it "shows the main simulation alone" do
      expect(page.simulation_error).to be_nil
      expect(page.result).to include(investment_count: 2, total_invested: 200.0)
      expect(page.result).not_to have_key(:comparison)
      expect(page.chart_data[:datasets].size).to eq(2)
    end
  end

  describe "symbols the price source has renamed" do
    subject(:page) do
      build_page(asset_symbol: "BK", comparison_asset_symbol: "MMC", amount: "100", start_date: 2.months.ago.to_date.to_s)
    end

    before do
      [create(:stock, symbol: "BNY"), create(:stock, symbol: "MRSH")].each do |stock|
        create(:stock_value, asset: stock, date: 2.months.ago, close: 100.0)
        create(:stock_value, asset: stock, date: 1.month.ago, close: 110.0)
      end
    end

    it "simulates the assets they became", :aggregate_failures do
      expect(page).to have_attributes(asset_symbol: "BNY", comparison_asset_symbol: "MRSH")
      expect(page.result).to include(:comparison)
    end
  end

  describe "a successful simulation" do
    subject(:page) do
      build_page(asset_symbol: stock.symbol, amount: "100", start_date: 2.months.ago.to_date.to_s)
    end

    let(:stock) { create(:stock, symbol: "WIN") }

    before do
      create(:stock_value, asset: stock, date: 2.months.ago, close: 100.0)
      create(:stock_value, asset: stock, date: 1.month.ago, close: 110.0)
    end

    it "computes a result, chart data, and chart options with no error" do
      expect(page.result).to be_present
      expect(page.simulation_error).to be_nil
      expect(page.chart_data[:labels]).to be_an(Array)
      expect(page.chart_options[:plugins][:title][:text]).to include("Investment Growth")
    end

    it "runs the simulation only once across repeated reads (memoized)" do
      allow(Investments::SimulationCalculatorService).to receive(:call).and_call_original

      3.times { page.result }

      expect(Investments::SimulationCalculatorService).to have_received(:call).once
    end
  end
end
