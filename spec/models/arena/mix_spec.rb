# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Mix do
  def row(symbol, percent) = { "symbol" => symbol, "percent" => percent }
  def mix(*rows, **fields) = described_class.build("mix" => rows, **fields.stringify_keys)
  def errors_for(*rows, **) = mix(*rows, **).tap(&:validate).errors.full_messages

  before { %w[SPY IEF GLD].each { |symbol| create(:etf, symbol: symbol, asset_values_count: 2) } }

  it "reads a submitted form, dropping the rows left empty, the largest part first", :aggregate_failures do
    book = described_class.build("mix" => { "0" => row("IEF", "32,5"), "1" => row("", ""), "2" => row("SPY", "60") },
                                 "rebalance" => "quarter")

    expect(book).to be_valid
    expect(book.to_config).to eq("mix" => [row("SPY", 60.0), row("IEF", 32.5)], "rebalance" => "quarter")
    expect(book.cash_percent).to eq(7.5)
    expect(described_class.build(book.to_config).to_config).to eq(book.to_config)
  end

  it "rebalances each year unless told otherwise" do
    expect(mix(row("SPY", 100)).rebalance).to eq("year")
  end

  it "takes the whole or less, added up without the rounding of floats", :aggregate_failures do
    expect(errors_for(row("SPY", 33.4), row("IEF", 33.3), row("GLD", 33.3))).to be_empty
    expect(errors_for(row("SPY", 1))).to be_empty
    expect(errors_for(row("SPY", 60), row("IEF", 40.5))).to eq(["The percentages add up to 100.5%. They can't go over 100%."])
  end

  it "says what is missing or wrong in a row", :aggregate_failures do
    expect(errors_for).to eq(["Choose at least one asset and its percentage."])
    expect(errors_for(row("SPY", 60), row("", 40))).to eq(["Choose the asset that gets 40%."])
    ["", "a lot", 0, 0.5, 101, "Infinity"].each do |percent|
      expect(errors_for(row("SPY", percent))).to eq(["Give SPY a percentage between 1 and 100."]), "with #{percent}"
    end
    expect(errors_for(row("SPY", 30), row("SPY", 30))).to eq(["There is more than one percentage for SPY."])
    expect(errors_for(row("EURUSD=X", 50))).to eq(["A strategy can't trade EURUSD=X."])
    expect(errors_for(row("SPY", 50), rebalance: "daily")).to eq(["Rebalance must be year, quarter, month or never"])
  end

  it "holds ten assets at most" do
    rows = Array.new(11) { |n| row(create(:stock, asset_values_count: 2).symbol, n + 1) }

    expect(errors_for(*rows.first(10))).to be_empty
    expect(errors_for(*rows)).to include("Choose at most 10 assets.")
  end

  it "follows a symbol that changed" do
    allow(SymbolsNames::Successors).to receive(:current).with("OLD").and_return("SPY")

    expect(mix(row("OLD", 60)).symbols).to eq(["SPY"])
  end

  describe "#due?" do
    {
      "month" => { "2026-01-31" => false, "2026-02-01" => true, "2027-01-02" => true },
      "quarter" => { "2026-03-31" => false, "2026-04-01" => true },
      "year" => { "2026-12-31" => false, "2027-01-01" => true, "2028-01-03" => true },
      "never" => { "2036-01-02" => false }
    }.each do |rebalance, days|
      it "waits for the next period with #{rebalance}", :aggregate_failures do
        days.each do |day, due|
          expect(mix(row("SPY", 60), rebalance: rebalance).due?(Date.new(2026, 1, 2), on: Date.iso8601(day))).to be(due), day
        end
      end
    end
  end

  it "can drift with several assets or some cash, and not as a single asset" do
    expect([mix(row("SPY", 60), row("IEF", 40)), mix(row("SPY", 60)), mix(row("SPY", 100))].map(&:drifts?)).to eq([true, true, false])
  end
end
