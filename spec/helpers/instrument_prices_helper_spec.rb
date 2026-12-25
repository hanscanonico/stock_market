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

  it "writes prices, changes and points the French way in French", :aggregate_failures do
    I18n.with_locale(:fr) do
      expect(helper.instrument_price(asset(:index, "EUR"), 8221.5596)).to eq("8\u202F221,56")
      expect(helper.instrument_price(asset(:interest_rate, "USD"), 5.014)).to eq("5,01\u00A0%")
      expect(move(asset(:stock, "USD"), -1234.5, -3.24, 345.67)).to eq("-3,24\u00A0$ (-1\u202F234,50\u00A0%)")
      expect(helper.signed_change(0.02, points: true)).to eq("+0,02 pt")
      expect(helper.signed_change(BigDecimal("8.7"), precision: 1)).to eq("+8,7\u00A0%")
    end
  end

  it "counts a converted index in money" do
    expect(helper.instrument_price(asset(:index, "EUR"), 8781.45, currency: "USD")).to eq("$8,781.45")
  end

  def move(instrument, change, amount, price, currency: instrument.currency)
    helper.price_move(instrument, change, amount: amount, price: price, currency: currency)
  end

  it "writes a move in the instrument's own unit, then in percent", :aggregate_failures do
    expect(move(asset(:stock, "USD"), 0.95, 3.24, 345.67)).to eq("+$3.24 (+0.95%)")
    expect(move(asset(:foreign_exchange, "USD"), -1.19, -0.0128, 1.0681)).to eq("-$0.0128 (-1.19%)")
    expect(move(asset(:foreign_exchange, "JPY"), 0.22, 0.351, 161.69)).to eq("+¥0.35 (+0.22%)")
    expect(move(asset(:index, "EUR"), -0.61, -50.1, 8221.56)).to eq("-50.10 (-0.61%)")
    expect(move(asset(:index, "EUR"), -0.61, -50.1, 8221.56, currency: "USD")).to eq("-$50.10 (-0.61%)")
    expect(move(asset(:interest_rate, "USD"), -0.054, -0.054, 5.03)).to eq("-0.05 pt")
  end

  it "gives a move the decimals of its price, and no sign to none", :aggregate_failures do
    expect(move(asset(:stock, "USD"), 0.15, 0.45, 300.0)).to eq("+$0.45 (+0.15%)")
    expect(move(asset(:crypto, "USD"), 2.58, 0.0012, 0.0477)).to eq("+$0.0012 (+2.58%)")
    expect(move(asset(:stock, "USD"), 0.0, 0.0, 76.01)).to eq("$0.00 (0.00%)")
    expect(move(asset(:stock, "USD"), 1.25, nil, nil)).to eq("+1.25%")
    expect(move(asset(:stock, "USD"), 352_624.49, 345.57, 345.67)).to eq("+$345.57 (+352,624.49%)")
  end

  it "gives the move of a coin under a cent the digits of its price", :aggregate_failures do
    expect(move(asset(:crypto, "USD"), 2.85, 0.0000875, 0.00315733)).to eq("+$0.000088 (+2.85%)")
    expect(move(asset(:crypto, "USD"), 2.5, 0.0001, 0.004)).to eq("+$0.0001 (+2.50%)")
    expect(move(asset(:crypto, "USD"), -0.4, -0.004, 1.0)).to eq("-$0.0040 (-0.40%)")
  end

  it "gives the percentage alone for a move too small for the digits of the price", :aggregate_failures do
    expect(move(asset(:crypto, "USD"), 0.01, 0.0000004, 0.0031)).to eq("+0.01%")
    expect(move(asset(:crypto, "USD"), -0.01, -0.0000004, 0.0031)).to eq("-0.01%")
  end

  it "gives no sign to a move that reads as zero", :aggregate_failures do
    expect(move(asset(:foreign_exchange, "USD"), 0.004, 0.00004, 1.0681)).to eq("$0.0000 (0.00%)")
    expect(move(asset(:index, "EUR"), -0.0001, -0.004, 8221.56)).to eq("0.00 (0.00%)")
  end

  it "leaves the sign out of a change too small to show", :aggregate_failures do
    expect(helper.signed_change(-0.003, points: true)).to eq("0.00 pt")
    expect(helper.signed_change(0.004)).to eq("0.00%")
    expect([0.004, -0.004, 0.005, -0.005].map { [helper.change_direction(it), helper.change_arrow(it)] })
      .to eq([["unchanged", nil], ["unchanged", nil], ["positive", "▲"], ["negative", "▼"]])
  end

  it "gives all the changes of a column the same decimals, with no sign on zero", :aggregate_failures do
    changes = %w[10 -3.8 0 -0.03 0.04].map { |change| BigDecimal(change) }

    expect(changes.map { |change| helper.signed_change(change) }).to eq(%w[+10.00% -3.80% 0.00% -0.03% +0.04%])
    expect(changes.map { |change| helper.signed_change(change, precision: 1) }).to eq(%w[+10.0% -3.8% 0.0% 0.0% 0.0%])
  end
end
