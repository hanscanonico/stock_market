# frozen_string_literal: true

require "rails_helper"

RSpec.describe InstrumentPricesHelper do
  def asset(factory, currency) = build_stubbed(factory, currency: currency)

  it "writes each kind of instrument in its own unit", :aggregate_failures do
    expect(helper.instrument_price(asset(:interest_rate, "USD"), 5.014)).to eq("5.01%")
    expect(helper.instrument_price(asset(:index, "EUR"), 8221.5596)).to eq("8,221.56")
    expect(helper.instrument_price(asset(:foreign_exchange, "USD"), 1.0681)).to eq("$1.0681")
    expect(helper.instrument_price(asset(:foreign_exchange, "JPY"), 161.691)).to eq("¥161.69")
    expect(helper.instrument_price(asset(:foreign_exchange, "KRW"), 1342.4)).to eq("₩1,342.40")
    expect(helper.instrument_price(asset(:stock, "USD"), 731.48)).to eq("$731.48")
    expect(helper.instrument_price(asset(:crypto, "USD"), 0.0477)).to eq("$0.0477")
    expect(helper.instrument_price(asset(:interest_rate, "USD"), nil)).to eq("—")
  end

  it "counts a converted index in money" do
    expect(helper.instrument_price(asset(:index, "EUR"), 8781.45, currency: "USD")).to eq("$8,781.45")
  end

  it "writes the change of a rate in points, and of a pair in its currency", :aggregate_failures do
    expect(helper.instrument_price_change(asset(:interest_rate, "USD"), 0.95)).to eq("+0.95 pt")
    expect(helper.instrument_price_change(asset(:interest_rate, "USD"), -0.054)).to eq("-0.05 pt")
    expect(helper.instrument_price_change(asset(:foreign_exchange, "USD"), -0.1284)).to eq("-$0.1284")
    expect(helper.instrument_price_change(asset(:foreign_exchange, "JPY"), 0.351)).to eq("¥0.35")
  end

  it "leaves the sign out of a change too small to show", :aggregate_failures do
    expect(helper.signed_change(-0.003, points: true)).to eq("0.00 pt")
    expect(helper.signed_change(0.004)).to eq("0.00%")
    expect([0.004, -0.004, 0.005, -0.005].map { [helper.change_direction(it), helper.change_arrow(it)] })
      .to eq([["unchanged", nil], ["unchanged", nil], ["positive", "▲"], ["negative", "▼"]])
  end

  def direction(asset, change, currency: asset.currency)
    helper.price_change_dd(asset, BigDecimal(change), currency: currency)[/class="(\w+)"/, 1]
  end

  it "gives a change the direction of what is written", :aggregate_failures do
    expect(helper.price_change_dd(asset(:stock, "USD"), BigDecimal("-0.0004"), currency: "USD")).to eq('<dd class="negative">-$0.0004</dd>')
    expect(%w[12.5 0.0001 0.00004].map { direction(asset(:stock, "USD"), it) }).to eq(%w[positive positive unchanged])
    expect(%w[0.004 -0.004 0].map { direction(asset(:foreign_exchange, "USD"), it) }).to eq(%w[positive negative unchanged])
  end

  it "gives none to a change written 0.00 for its kind of instrument", :aggregate_failures do
    changes = %w[0.005 0.004 -0.004 -0.005]
    directions = %w[positive unchanged unchanged negative]

    expect(changes.map { direction(asset(:interest_rate, "USD"), it) }).to eq(directions)
    expect(changes.map { direction(asset(:index, "EUR"), it) }).to eq(directions)
    expect(changes.map { direction(asset(:foreign_exchange, "JPY"), it) }).to eq(directions)
    expect(direction(asset(:index, "EUR"), "0.004", currency: "USD")).to eq("positive")
  end

  it "signs a percentage and keeps its decimals, zero counting as a rise" do
    changes = ["1.5", "-0.55", "0", "-0.03"].map { |change| BigDecimal(change) }

    expect(changes.map { |change| helper.signed_percent(change) }).to eq(%w[+1.5% -0.55% +0.0% -0.03%])
    expect(helper.signed_percent(changes.last.round(1))).to eq("+0.0%")
  end
end
