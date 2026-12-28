# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Rotation do
  def rotation(**) = described_class.build({ symbols: %w[SPY IEF GLD], top_n: 1, months: 6, ** })
  def errors_for(**) = rotation(**).tap(&:validate).errors.full_messages

  before { %w[SPY IEF GLD].each { |symbol| create(:etf, symbol: symbol, asset_values_count: 2) } }

  it "reads a submitted form, and keeps the list in order", :aggregate_failures do
    book = described_class.build("symbols" => ["", "SPY", "IEF", "SPY"], "top_n" => "1", "months" => "12", "rebalance" => "week", "refuge" => "GLD")

    expect(book).to be_valid
    expect(book.to_config).to eq("symbols" => %w[IEF SPY], "rebalance" => "week", "refuge" => "GLD")
    expect(described_class.build(book.to_config).to_config).to eq(book.to_config)
  end

  it "picks each month unless told otherwise, and then holds what fell all the same" do
    expect(rotation(refuge: "").to_config).to eq("symbols" => %w[GLD IEF SPY], "rebalance" => "month")
  end

  it "trades its list and what it falls back on, which cash isn't", :aggregate_failures do
    expect(rotation(symbols: %w[SPY IEF], refuge: "GLD")).to have_attributes(symbols: %w[IEF SPY GLD], listed: %w[IEF SPY])
    expect(rotation(symbols: %w[SPY IEF], refuge: "cash").symbols).to eq(%w[IEF SPY])
    expect(rotation(refuge: "GLD").symbols).to eq(%w[GLD IEF SPY])
  end

  it "needs something to choose between", :aggregate_failures do
    expect(errors_for(symbols: [])).to eq(["Give it assets to choose from."])
    expect(errors_for(symbols: %w[SPY])).to eq(["It would always hold everything on its list. Give it fewer places or more assets, or say what to hold in place of one that fell."])
    expect(errors_for(top_n: "3")).to eq(errors_for(symbols: %w[SPY]))
    expect(errors_for(symbols: %w[SPY], refuge: "cash")).to be_empty
    expect(errors_for(top_n: 3, refuge: "cash")).to be_empty
  end

  it "says what is wrong with an asset or the schedule", :aggregate_failures do
    expect(errors_for(refuge: "EURUSD=X")).to eq(["A strategy can't trade EURUSD=X."])
    expect(errors_for(rebalance: "never")).to eq(["Rebalance must be week, month, quarter or year"])
  end

  it "picks from ten assets at most, besides what it falls back on", :aggregate_failures do
    symbols = Array.new(11) { create(:stock, asset_values_count: 2).symbol }

    expect(errors_for(symbols: symbols.first(10), refuge: "GLD")).to be_empty
    expect(errors_for(symbols: symbols)).to eq(["Choose at most 10 assets."])
  end

  it "follows symbols that changed" do
    allow(SymbolsNames::Successors).to receive(:current).and_call_original
    allow(SymbolsNames::Successors).to receive(:current).with("OLD").and_return("SPY")

    expect(rotation(symbols: %w[OLD IEF], refuge: "OLD")).to have_attributes(listed: %w[IEF SPY], refuge: "SPY")
  end

  describe "#due?" do
    {
      "week" => { "2026-02-05" => false, "2026-02-06" => true },
      "month" => { "2026-02-27" => false, "2026-02-28" => true, "2026-03-02" => true },
      "quarter" => { "2026-04-29" => false, "2026-04-30" => true },
      "year" => { "2027-01-29" => false, "2027-01-30" => true }
    }.each do |rebalance, days|
      it "counts each #{rebalance} from the day it started, whenever it last picked", :aggregate_failures do
        days.each do |day, due|
          start = Date.new(2026, 1, 30)
          expect(rotation(rebalance: rebalance).due?(start, on: Date.iso8601(day), since: start)).to be(due), day
        end
      end
    end

    it "keeps to the days of the first month if the picks waited for a price", :aggregate_failures do
      start = Date.new(2026, 1, 2)
      waited_until = Date.new(2026, 2, 5)

      expect(rotation.due?(waited_until, on: Date.new(2026, 3, 1), since: start)).to be(false)
      expect(rotation.due?(waited_until, on: Date.new(2026, 3, 2), since: start)).to be(true)
    end
  end
end
