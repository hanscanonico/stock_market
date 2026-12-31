# frozen_string_literal: true

require "rails_helper"

RSpec.describe Investments::SimulationPage do
  include ActiveSupport::Testing::TimeHelpers

  def build_page(**params) = described_class.build(params: ActionController::Parameters.new(params))

  describe "the example that the page opens on" do
    let(:spy) { create(:etf, symbol: "SPY") }

    before do
      travel_to Time.utc(2026, 12, 23, 17)
      seed_asset_values(spy, Array.new(4) { |i| Date.new(2026, 9, 22) >> i }) { |_date, i| { close: i == 3 ? 200.0 : 100.0 } }
    end

    it "puts $200 a month in SPY over ten years, and is no simulation of the visitor's", :aggregate_failures do
      page = build_page

      expect(page).to have_attributes(asked?: false, error: nil, asset: spy, comparison_asset: nil, amount: 200.0,
                                      frequency: "monthly", start_date: Date.new(2016, 12, 23), ended_on: nil)
      expect(page.result).to include(investment_count: 3, total_invested: 600.0, final_value: 1_200.0)
    end

    it "stands in for what an address leaves out" do
      page = build_page(amount: "100")

      expect(page).to have_attributes(asked?: true, error: nil, asset: spy, start_date: Date.new(2016, 12, 23))
      expect(page.result).to include(total_invested: 300.0)
    end

    it "is worked out once, then follows the current price", :aggregate_failures do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      allow(Investments::SimulationCalculatorService).to receive(:call).and_call_original
      spy.update!(last_synced_at: Time.current)
      expect(build_page.result).to include(final_value: 1_200.0)

      quote = LiveQuotes::Quote.new(symbol: "SPY", price: 150.0, previous_close: 200.0, at: Time.current, zone: "America/New_York",
                                    opens_at: 1.hour.ago, closes_at: 1.hour.from_now, fetched_at: Time.current, points: [], drawn_at: Time.current)
      LiveQuotes::Board.write([quote], asked: ["SPY"])
      expect(build_page.result).to include(final_value: 900.0, gain_loss_percent: 50.0, final_price: 150.0)
      expect(build_page.waiting_change).to be_within(0.001).of(((600 / 900r) - 1) * 100)
      expect(Investments::SimulationCalculatorService).to have_received(:call).once
    end

    it "is on a world fund in euros on French pages", :aggregate_failures do
      world = create(:etf, symbol: "IWDA.AS", currency: "EUR")
      seed_asset_values(world, [Date.new(2026, 11, 23), Date.new(2026, 12, 22)]) { |_date, i| { close: [50.0, 100.0][i] } }

      I18n.with_locale(:fr) do
        expect(build_page).to have_attributes(asked?: false, error: nil, asset: world, amount: 200.0, frequency: "monthly")
        expect(build_page.result).to include(total_invested: 200.0, final_value: 400.0)
        expect(build_page.chart_data[:datasets].first[:label]).to eq("Argent investi")
      end
      expect(build_page.asset).to eq(spy)
    end

    it "has an asset of the site for each language", :aggregate_failures do
      expect(described_class::EXAMPLE_ASSETS.keys).to match_array(I18n.available_locales)
      expect(Asset.all_defined_symbols.pluck(:symbol)).to include(*described_class::EXAMPLE_ASSETS.values)
    end

    it "is kept for each language, whose chart has its own words" do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      stub_const("#{described_class}::EXAMPLE_ASSETS", { en: "SPY", fr: "SPY" })
      spy.update!(last_synced_at: Time.current)

      labels = %i[en fr].map { |locale| I18n.with_locale(locale) { build_page.chart_data[:datasets].first[:label] } }
      expect(labels).to eq(["Money invested", "Argent investi"])
    end

    it "is worked out again another day" do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      spy.update!(last_synced_at: Time.current)

      expect { travel_to Time.utc(2026, 12, 24, 1) }
        .to change { build_page.result[:start_date] }.from(Date.new(2026, 9, 23)).to(Date.new(2026, 9, 24))
    end

    it "leaves the page without a result, and without an error, if SPY isn't stored", :aggregate_failures do
      spy.update!(symbol: "OTHER")

      expect(build_page).to have_attributes(asset: nil, result: nil, error: nil)
    end
  end

  describe "what is typed" do
    it "gives an amount above zero that can be written, or none", :aggregate_failures do
      expect(build_page(amount: "150.5").amount).to eq(150.5)
      expect(["", "0", "-5", "abc", "1e400", "1000000001"].map { |typed| build_page(amount: typed).amount }).to all(be_nil)
    end

    it "buys every month unless it is once or every year", :aggregate_failures do
      expect(%w[once yearly weekly].map { |typed| build_page(frequency: typed).frequency }).to eq(%w[once yearly monthly])
      expect(%w[once yearly weekly].map { |typed| build_page(frequency: typed).once? }).to eq([true, false, false])
    end

    it "gives a date, or none for one that can't be read", :aggregate_failures do
      expect(build_page(start_date: "2025-01-01").start_date).to eq(Date.new(2025, 1, 1))
      expect(["", "not-a-date"].map { |typed| build_page(start_date: typed).start_date }).to all(be_nil)
    end

    it "ends at the latest today", :aggregate_failures do
      expect(build_page(end_date: Date.tomorrow.to_s)).to have_attributes(end_date: Date.current, ended_on: nil)
      expect(build_page(end_date: "")).to have_attributes(end_date: Date.current, ended_on: nil)
      expect(build_page(end_date: Date.yesterday.to_s)).to have_attributes(end_date: Date.yesterday, ended_on: Date.yesterday)
    end

    it "compares an asset with another one only" do
      create(:stock, symbol: "AAPL")

      expect(build_page(asset_symbol: "AAPL", comparison_asset_symbol: "AAPL").comparison_asset).to be_nil
    end
  end

  it "knows the same simulation asked for in other words", :aggregate_failures do
    %w[AAPL MSFT].each { |symbol| create(:stock, symbol: symbol) }
    asked = { asset_symbol: "AAPL", amount: "200", start_date: "2024-03-01" }
    same = [asked.merge(frequency: "monthly", comparison_asset_symbol: ""), asked.merge(amount: "200.0", end_date: Date.current.to_s)]
    others = [asked.merge(amount: "300"), asked.merge(frequency: "yearly"), asked.merge(frequency: "once"), asked.merge(comparison_asset_symbol: "MSFT"),
              asked.merge(asset_symbol: "MSFT"), asked.merge(start_date: "2024-03-02"), asked.merge(end_date: "2024-06-03")]

    expect(same.map { |params| build_page(**params).fingerprint }).to all(eq(build_page(**asked).fingerprint))
    expect([asked, *others].map { |params| build_page(**params).fingerprint }.uniq.size).to eq(8)
  end

  describe "#waiting_change" do
    let(:plan) { { amount: "90", start_date: "2026-01-02", end_date: "2026-04-02", frequency: "monthly" } }

    before do
      closes = { Date.new(2026, 1, 2) => 100, Date.new(2026, 2, 2) => 200, Date.new(2026, 3, 2) => 180, Date.new(2026, 4, 2) => 200 }
      %w[AAPL MSFT].each { |symbol| seed_asset_values(create(:stock, symbol: symbol), closes.keys) { |date, _| { close: closes[date] } } }
    end

    def change_of(**params) = build_page(asset_symbol: "AAPL", **plan, **params).waiting_change

    it "compares the plan with the same payments, all put in at the fall" do
      bought_monthly = (0.9 + 0.45 + 0.5) * 200

      expect(change_of).to be_within(0.001).of(((1.5 * 200 / bought_monthly) - 1) * 100)
    end

    it "has nothing to compare with a plan worth nothing" do
      seed_asset_values(Asset.find_by_symbol("AAPL"), [Date.new(2026, 4, 3)]) { { close: 0 } }

      expect(change_of(end_date: "2026-04-03")).to be_nil
    end

    it "is only for one asset bought several times", :aggregate_failures do
      expect(change_of(comparison_asset_symbol: "MSFT")).to be_nil
      expect(change_of(frequency: "once")).to be_nil
      expect(change_of(end_date: "2026-01-20")).to be_nil
    end
  end

  describe "#error" do
    let(:stock) { create(:stock, symbol: "MSFT") }

    before { create(:stock_value, asset: stock, date: Date.new(2026, 1, 2), close: 100.0) }

    def error_of(**params) = build_page(asset_symbol: stock.symbol, amount: "100", start_date: "2026-01-01", **params).error

    it "is nil for a simulation that has a result" do
      expect(error_of).to be_nil
    end

    it "says what is missing or wrong in the form", :aggregate_failures do
      expect(error_of(asset_symbol: "")).to eq(:no_asset)
      expect(error_of(asset_symbol: "NOPE")).to eq(:no_asset)
      expect(error_of(amount: "0")).to eq(:no_amount)
      expect(error_of(start_date: "")).to eq(:no_start_date)
      expect(error_of(end_date: "2025-12-31")).to eq(:start_after_end)
    end

    it "tells a period that has yet to begin from one in the wrong order", :aggregate_failures do
      expect(error_of(start_date: Date.tomorrow.to_s, end_date: 1.year.from_now.to_date.to_s)).to eq(:start_in_future)
      expect(error_of(start_date: Date.tomorrow.to_s, end_date: "")).to eq(:start_in_future)
    end

    it "is a lack of prices if none is stored in the period, a single day included", :aggregate_failures do
      expect(error_of(start_date: "2024-01-01", end_date: "2024-06-01")).to eq(:no_data)
      stock.asset_values.delete_all
      expect(error_of(start_date: Date.current.to_s, end_date: Date.current.to_s)).to eq(:no_data)
    end

    it "gives the reason why an asset can't be simulated, on either side", :aggregate_failures do
      rate = create(:interest_rate, symbol: "^TNX")
      volatility = create(:index, symbol: "^VIX")

      expect(build_page(asset_symbol: "^TNX", comparison_asset_symbol: "MSFT"))
        .to have_attributes(result: nil, error: :rate, unbuyable_asset: rate)
      expect(build_page(asset_symbol: "MSFT", comparison_asset_symbol: "^VIX"))
        .to have_attributes(result: nil, error: :not_buyable, unbuyable_asset: volatility)
      expect(error_of(comparison_asset_symbol: create(:index, symbol: "^GSPC").symbol)).to be_nil
    end
  end

  describe "a comparison" do
    let(:french) { create(:stock, symbol: "MC.PA", name: "LVMH", currency: "EUR") }
    let(:american) { create(:stock, symbol: "AAPL", name: "Apple", currency: "USD") }
    let(:unpriced) { create(:stock, symbol: "NEW") }

    before do
      seed_asset_values(french, [Date.new(2026, 1, 2), Date.new(2026, 2, 2)]) { |_date, i| { close: 100.0 + (50 * i) } }
      seed_asset_values(american, [Date.new(2026, 1, 2), Date.new(2026, 2, 2)]) { |_date, i| { close: 100.0 + (100 * i) } }
    end

    def page_for(asset, compared_with = nil)
      build_page(asset_symbol: asset.symbol, comparison_asset_symbol: compared_with&.symbol, amount: "100",
                 start_date: "2026-01-02", end_date: "2026-02-02")
    end

    it "keeps both sides in the order asked for, and ranks them by return", :aggregate_failures do
      page = page_for(french, american)

      expect(page.sides.map(&:asset)).to eq([french, american])
      expect(page.ranked_sides.map(&:asset)).to eq([american, french])
      expect(page).to have_attributes(compared?: true, left_out: nil, starts_apart?: false)
    end

    it "leaves out an asset without a price in the period, and names it", :aggregate_failures do
      page = page_for(american, unpriced)

      expect(page).to have_attributes(compared?: false, left_out: unpriced, error: nil)
      expect(page.sides.map(&:asset)).to eq([american])
      expect(page.chart_data[:datasets].size).to eq(2)
    end

    it "has one unit on the chart's axis, unless there are two currencies", :aggregate_failures do
      formats = [page_for(french), page_for(french, american)].map { |page| page.chart_options.dig(:scales, :y, :ticks, :format) }
      expect(formats).to match([include(style: "currency", currency: "EUR", symbol: "€"), {}])

      expect(page_for(french, american).chart_units).to eq("LVMH in €, AAPL in $")
      expect(I18n.with_locale(:fr) { page_for(french, american).chart_units }).to eq("LVMH en €, AAPL en $")
      expect(page_for(american).chart_units).to be_nil
    end

    it "gives each line its own currency on an axis without one", :aggregate_failures do
      units = [page_for(french, american), page_for(american)].map do |page|
        page.chart_data[:datasets].map { |line| [line[:name], line.dig(:format, :symbol)] }
      end

      expect(units.first).to eq([["Invested", nil], %w[LVMH €], %w[AAPL $]])
      expect(units.last).to eq([["Invested", nil], ["AAPL", nil]])
    end

    it "names the assets drawn to those who can't see the chart, in the language of the page", :aggregate_failures do
      expect(page_for(french, american).chart_label)
        .to eq("Value over time of what was invested in LVMH and AAPL, beside the money invested")
      expect(page_for(american, unpriced).chart_label)
        .to eq("Value over time of what was invested in AAPL, beside the money invested")
      expect(I18n.with_locale(:fr) { page_for(french, american).chart_label }).to include("LVMH et AAPL")
    end
  end

  describe "a stock that is gone" do
    let(:gone) { create(:stock, symbol: "GONE") }
    let(:plan) { { asset_symbol: "GONE", amount: "100", frequency: "monthly", start_date: "2026-06-15" } }

    before do
      travel_to Time.utc(2026, 12, 23, 17)
      closes = { gone => [Date.new(2026, 6, 15), Date.new(2026, 9, 18)], create(:stock, symbol: "HERE") => [Date.new(2026, 6, 15), Date.new(2026, 12, 22)] }
      closes.each { |stock, (first, last)| seed_asset_values(stock, (first..last).select(&:on_weekday?)) { { close: 10 } } }
    end

    it "is bought, and valued, up to its last close", :aggregate_failures do
      page = build_page(**plan)

      expect(page).to have_attributes(end_date: Date.new(2026, 9, 18), ended_on: Date.new(2026, 9, 18), asked_end_date: Date.current, error: nil)
      expect(page.result).to include(investment_count: 4, total_invested: 400.0)
      expect(page.live_prices.symbols).to be_empty
    end

    it "ends the plan of the asset it is compared with, on either side", :aggregate_failures do
      [%w[GONE HERE], %w[HERE GONE]].each do |first, second|
        page = build_page(**plan, asset_symbol: first, comparison_asset_symbol: second)

        expect(page.ended_on).to eq(Date.new(2026, 9, 18))
        expect(page.sides.map { |side| side.result[:investment_count] }).to eq([4, 4])
      end
    end

    it "ends a plan that starts on its last close, and is left out by one that starts after", :aggregate_failures do
      expect(build_page(**plan, asset_symbol: "HERE", comparison_asset_symbol: "GONE", start_date: "2026-09-18"))
        .to have_attributes(ended_on: Date.new(2026, 9, 18), compared?: true)

      page = build_page(**plan, asset_symbol: "HERE", comparison_asset_symbol: "GONE", start_date: "2026-10-01")

      expect(page).to have_attributes(error: nil, ended_on: nil, compared?: false, left_out: gone)
      expect(page.result).to include(investment_count: 3)
      expect(page.live_prices.symbols).to eq(%w[HERE])
      expect(build_page(**plan, comparison_asset_symbol: "HERE", start_date: "2026-10-01").error).to eq(:no_data)
    end

    it "ends a plan that starts by default only if it was quoted ten years before the end", :aggregate_failures do
      seed_asset_values(create(:stock, symbol: "OLD"), [Date.new(2015, 6, 15), Date.new(2015, 9, 18)]) { { close: 10 } }
      unstarted = plan.except(:start_date).merge(asset_symbol: "HERE")

      expect(build_page(**unstarted, comparison_asset_symbol: "GONE"))
        .to have_attributes(start_date: Date.new(2016, 9, 18), ended_on: Date.new(2026, 9, 18), compared?: true)
      expect(build_page(**unstarted, comparison_asset_symbol: "OLD"))
        .to have_attributes(start_date: Date.new(2016, 12, 23), ended_on: nil, left_out: Asset.find_by_symbol("OLD"))
    end

    it "keeps an earlier end, and has no price for a plan that starts later", :aggregate_failures do
      expect(build_page(**plan, end_date: "2026-08-20").end_date).to eq(Date.new(2026, 8, 20))
      expect(build_page(**plan, start_date: "2026-10-01").error).to eq(:no_data)
      expect(build_page(**plan, start_date: "2026-10-01", end_date: "2026-09-25").error).to eq(:start_after_end)
    end

    it "runs up to today while its prices are only late" do
      late = create(:stock, symbol: "AAPL")
      seed_asset_values(late, [Date.new(2026, 6, 15), Date.new(2026, 9, 18)]) { { close: 10 } }

      expect(build_page(**plan, asset_symbol: "AAPL").ended_on).to be_nil
    end
  end

  it "simulates the assets that renamed symbols became", :aggregate_failures do
    renamed = %w[BNY MRSH].map { |symbol| create(:stock, symbol: symbol) }
    renamed.each { |stock| seed_asset_values(stock, [Date.new(2026, 1, 2), Date.new(2026, 2, 2)]) { { close: 100.0 } } }
    page = build_page(asset_symbol: "BK", comparison_asset_symbol: "MMC", start_date: "2026-01-02")

    expect(page).to have_attributes(asset: renamed.first, comparison_asset: renamed.second)
    expect(page.result).to include(:comparison)
  end
end
