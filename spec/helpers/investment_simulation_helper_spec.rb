# frozen_string_literal: true

require "rails_helper"

RSpec.describe InvestmentSimulationHelper do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to(Time.utc(2026, 3, 3, 12)) }

  def page_of(**params)
    Investments::SimulationPage.build(params: ActionController::Parameters.new(params))
  end

  def text(html) = Nokogiri::HTML.fragment(html).text.tr("\u00a0\u202f", " ").squish

  def simulate(asset, compared_with = nil, **params)
    page_of(asset_symbol: asset.symbol, comparison_asset_symbol: compared_with&.symbol, amount: "100",
            start_date: "2026-01-02", end_date: "2026-03-02", **params)
  end

  def trade(asset, *closes)
    seed_asset_values(asset, Array.new(closes.size) { |i| Date.new(2026, 1, 2) >> i }) { |_date, i| { close: closes[i] } }
    asset
  end

  let(:stock) { trade(create(:stock, symbol: "AAPL", currency: "USD"), 100.0, 200.0, 200.0) }

  # Its prices start a month after those of the others.
  let(:late) do
    create(:stock, symbol: "LATE").tap do |asset|
      seed_asset_values(asset, [Date.new(2026, 2, 2), Date.new(2026, 3, 2)]) { |_date, i| { close: [10.0, 30.0][i] } }
    end
  end

  describe "the sentence above the chart" do
    it "says what was put in, from which month, and what it would have been worth", :aggregate_failures do
      expect(text(helper.simulation_outcome(simulate(stock))))
        .to eq("$100 a month in Apple from January 2026 would have been worth $300 on March 2, 2026.")
      expect(text(helper.simulation_gain(simulate(stock).sides.first))).to eq("+$100 (+50.0%) on $200 invested")
      expect(text(helper.simulation_outcome(simulate(stock, frequency: "yearly", end_date: ""))))
        .to eq("$100 a year in Apple since January 2026 would be worth $200 today.")
    end

    it "gives the better return first, and one amount for each currency", :aggregate_failures do
      other = trade(create(:stock, symbol: "MC.PA", name: "LVMH", currency: "EUR"), 100.0, 100.0, 300.0)

      expect(text(helper.simulation_outcome(simulate(stock, other))))
        .to eq("€100 or $100 a month from January 2026 to March 2026 would have returned 200.0% in LVMH and 50.0% in Apple.")
    end

    it "gives the start of each if one began later", :aggregate_failures do
      expect(text(helper.simulation_outcome(simulate(stock, late))))
        .to eq("$100 a month would have returned 200.0% in LATE from February 2026 to March 2026, and 50.0% in Apple from January 2026 to March 2026.")
      expect(text(helper.simulation_outcome(simulate(stock, late, frequency: "once", end_date: ""))))
        .to eq("$100 would have returned 200.0% in LATE since February 2, 2026 and 100.0% in Apple since January 2, 2026.")
      I18n.with_locale(:fr) do
        expect(text(helper.simulation_outcome(simulate(stock, late, end_date: ""))))
          .to eq("Avec 100 $ par mois, le rendement aurait été de 100,0 % sur LATE depuis février 2026 et de 33,3 % sur Apple depuis janvier 2026.")
        expect(text(helper.simulation_outcome(simulate(stock, late, frequency: "once"))))
          .to eq("Avec 100 $, le rendement aurait été de 200,0 % sur LATE entre le 2 février 2026 et le 2 mars 2026, " \
                 "et de 100,0 % sur Apple entre le 2 janvier 2026 et le 2 mars 2026.")
      end
    end

    it "is written in French the French way", :aggregate_failures do
      other = trade(create(:stock, symbol: "MSFT", currency: "USD"), 100.0, 100.0, 50.0)
      I18n.with_locale(:fr) do
        expect(text(helper.simulation_outcome(simulate(stock))))
          .to eq("Avec 100 $ par mois sur Apple dès janvier 2026, vous auriez eu 300 $ le 2 mars 2026.")
        expect(text(helper.simulation_outcome(simulate(stock, end_date: "")))).to match(/\AAvec 100 \$ par mois .+, vous auriez .+ aujourd'hui\.\z/)
        expect(text(helper.simulation_outcome(simulate(stock, other))))
          .to eq("Avec 100 $ par mois entre janvier 2026 et mars 2026, le rendement aurait été de 50,0 % sur Apple et de −50,0 % sur Microsoft.")
        expect(text(helper.simulation_gain(simulate(stock).sides.first))).to eq("+100 $ (+50,0 %) pour 200 $ investis")
      end
    end
  end

  describe "the sentence of a fund" do
    def fund(symbol) = trade(create(:etf, symbol: symbol, currency: "USD"), 100.0, 200.0, 200.0)

    it "says what the fund holds, or gives its ticker if that has no name here", :aggregate_failures do
      expect(text(helper.simulation_outcome(simulate(fund("SPY")))))
        .to eq("$100 a month in the S&P 500 (SPY) from January 2026 would have been worth $300 on March 2, 2026.")
      expect(text(helper.simulation_outcome(simulate(fund("VTI"))))).to start_with("$100 a month in VTI from January 2026")
      I18n.with_locale(:fr) do
        expect(text(helper.simulation_outcome(simulate(fund("IWDA.AS"))))).to start_with("Avec 100 $ par mois sur le MSCI World (IWDA.AS) dès")
      end
    end
  end

  describe "the sentence of a single purchase" do
    let(:other) { trade(create(:stock, symbol: "MSFT", currency: "USD"), 100.0, 100.0, 50.0) }

    it "gives its day", :aggregate_failures do
      expect(text(helper.simulation_outcome(simulate(stock, frequency: "once"))))
        .to eq("$100 in Apple from January 2, 2026 would have been worth $200 on March 2, 2026.")
      expect(text(helper.simulation_outcome(simulate(stock, frequency: "once", end_date: ""))))
        .to eq("$100 in Apple since January 2, 2026 would be worth $200 today.")
      expect(text(helper.simulation_outcome(simulate(stock, other, frequency: "once"))))
        .to eq("$100 from January 2, 2026 to March 2, 2026 would have returned 100.0% in Apple and −50.0% in Microsoft.")
      expect(text(helper.simulation_outcome(simulate(stock, other, frequency: "once", end_date: ""))))
        .to eq("$100 since January 2, 2026 would have returned 100.0% in Apple and −50.0% in Microsoft.")
    end

    it "is written in French the French way", :aggregate_failures do
      I18n.with_locale(:fr) do
        expect(text(helper.simulation_outcome(simulate(stock, frequency: "once"))))
          .to eq("Avec 100 $ sur Apple dès le 2 janvier 2026, vous auriez eu 200 $ le 2 mars 2026.")
        expect(text(helper.simulation_outcome(simulate(stock, frequency: "once", end_date: ""))))
          .to eq("Avec 100 $ sur Apple depuis le 2 janvier 2026, vous auriez 200 $ aujourd'hui.")
        expect(text(helper.simulation_outcome(simulate(stock, other, frequency: "once"))))
          .to eq("Avec 100 $ entre le 2 janvier 2026 et le 2 mars 2026, le rendement aurait été de 100,0 % sur Apple et de −50,0 % sur Microsoft.")
      end
    end
  end

  describe "#simulation_notes" do
    let(:sp500) { trade(create(:index, symbol: "^GSPC", name: "S&P 500", currency: "USD"), 100.0, 100.0, 100.0) }
    let(:cac40) { trade(create(:index, symbol: "^FCHI", name: "CAC 40", currency: "EUR"), 100.0, 100.0, 100.0) }
    let(:dax) { trade(create(:index, symbol: "^GDAXI", name: "DAX 40", currency: "EUR"), 100.0, 100.0, 100.0) }

    it "names the indexes that leave dividends out, and only them", :aggregate_failures do
      expect(helper.simulation_notes(simulate(sp500, frequency: "once")))
        .to eq(["S&P 500: dividends are left out, as in the index itself, so its amounts are lower than those of a fund that reinvests them."])
      expect(helper.simulation_notes(simulate(cac40, sp500)).last)
        .to eq("CAC 40 and S&P 500: dividends are left out, as in the indexes themselves, so their amounts are lower than those of funds that reinvest them.")
      expect(helper.simulation_notes(simulate(cac40, dax)).sole).to start_with("CAC 40: dividends are left out, as in the index itself")
      expect(helper.simulation_notes(simulate(stock, frequency: "once"))).to be_empty
    end

    it "says that a stock is gone where its last close ends the plan before the end asked for", :aggregate_failures do
      gone = trade(create(:stock, symbol: "GONE"), 100.0, 200.0)
      notice = "The symbol GONE is no longer quoted. Its last price is from Feb 2, 2026."

      expect([helper.simulation_notes(simulate(gone)), helper.simulation_notes(simulate(stock, gone))]).to eq([[notice], [notice]])
      expect(I18n.with_locale(:fr) { helper.simulation_notes(simulate(gone)) }).to eq(["Le symbole GONE n'est plus coté. Son dernier prix date du 2 février 2026."])
      expect(helper.simulation_notes(simulate(gone, end_date: "2026-02-02"))).to be_empty
    end
  end

  describe "#simulation_waiting" do
    def told(change) = helper.simulation_waiting(instance_double(Investments::SimulationPage, waiting_change: change))

    it "says what waiting for a fall would have changed", :aggregate_failures do
      waiting = "Waiting each time for a price 10% below the highest so far would have"

      expect(told(-2.46)).to eq("#{waiting} left you with 2.5% less.")
      expect(told(18.92)).to eq("#{waiting} left you with 18.9% more.")
      expect([told(-0.04), told(0.04)]).to all(eq("#{waiting} made almost no difference."))
      expect(I18n.with_locale(:fr) { text(told(-2.46)) })
        .to eq("Attendre à chaque fois un prix 10 % sous le plus haut atteint vous aurait laissé 2,5 % de moins.")
      expect(told(nil)).to be_nil
    end
  end

  describe "#simulation_rows" do
    it "leaves the outcome of one asset to the sentence above, and repeats it beside another", :aggregate_failures do
      expect(helper.simulation_rows(simulate(stock)).map(&:first))
        .to eq(["Purchases", "Quantity held", "Average price paid", "Price on March 2, 2026"])

      other = trade(create(:stock, symbol: "MSFT"), 50.0, 50.0, 40.0)
      rows = helper.simulation_rows(simulate(stock, other)).to_h { |title, figures| [title, figures.map { text(it) }] }
      expect(rows).to include("Invested" => ["$200", "$200"], "Worth on March 2, 2026" => ["$300", "$160"],
                              "Gain or loss" => ["+$100", "−$40"], "Return" => ["+50.0%", "−20.0%"])
      expect(rows).not_to have_key("First purchase")
    end

    it "gives a single purchase the price it was made at" do
      asset = trade(create(:stock), 494.985)
      rows = helper.simulation_rows(simulate(asset, amount: "200", end_date: "2026-01-02")).to_h

      expect(rows.values_at("Average price paid", "Price on January 2, 2026").flatten.map { text(it) }).to eq(["$494.99"] * 2)
    end

    it "gives a purchase that isn't repeated its price and its day", :aggregate_failures do
      expect(helper.simulation_rows(simulate(stock, frequency: "once")).map(&:first)).to eq(["Quantity held", "Price paid", "Price on March 2, 2026"])
      expect(helper.simulation_rows(simulate(stock, late, frequency: "once")).first).to eq(["Bought on", ["January 2, 2026", "February 2, 2026"]])
    end

    it "gives the first purchase of each if one began later" do
      expect(helper.simulation_rows(simulate(stock, late)).first).to eq(["First purchase", ["January 2026", "February 2026"]])
    end
  end

  describe "#simulation_price" do
    it "is written in the unit and the decimals of the instrument", :aggregate_failures do
      expect(helper.simulation_price(build_stubbed(:foreign_exchange, currency: "USD"), 1.0771)).to eq("$1.0771")
      expect(helper.simulation_price(build_stubbed(:index, currency: "EUR"), 8109.27)).to eq("8,109.27")
      expect(helper.simulation_price(build_stubbed(:stock, currency: "EUR"), 104.761)).to eq("€104.76")
      expect(helper.simulation_price(build_stubbed(:crypto, currency: "USD"), 0.00315733)).to eq("$0.003157")
      expect(helper.simulation_price(build_stubbed(:stock, currency: "USD"), 0.0001)).to eq("$0.0001")
    end
  end

  it "offers the same four periods to everybody, each with its dates" do
    buttons = Nokogiri::HTML.fragment(helper.simulation_period_buttons).css("button")

    expect(buttons.map(&:text)).to eq(%w[1Y 5Y 10Y 20Y])
    expect(buttons.last["data-quick-select-start-date-param"]).to eq(20.years.ago.to_date.iso8601)
  end
end
