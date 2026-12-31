# frozen_string_literal: true

require "rails_helper"

RSpec.describe SmallNumber do
  def decimals(*values, **) = values.map { |value| described_class.decimals(value, **) }

  it "are four, or those of four significant digits" do
    expect(decimals(0.3216, BigDecimal("0.0502303"), 0.003157325, -0.0009876)).to eq([4, 5, 6, 7])
  end

  it "leave out the zeros past the fourth" do
    expect(decimals(0.0001, 0.05, 0.0034, 0.00315, 0)).to eq([4, 4, 4, 5, 4])
  end

  it "stop at eight, so that a rounding error reads as zero" do
    expect(decimals(0.000001234, 1.2e-17)).to eq([8, 4])
  end

  it "follow the size of another number", :aggregate_failures do
    expect(decimals(0.000023, 0.0034, scale: 0.003157)).to eq([6, 4])
    expect(decimals(2.00015, scale: 0.00015)).to eq([5])
  end

  it "are as many as it takes to tell a value from the threshold it is past", :aggregate_failures do
    beside = ->(threshold, *values) { values.map { |value| described_class.decimals_beside(threshold, value) } }

    expect(beside[30, 27.4, 29.9951, 29.99996, 30, 30.0012]).to eq([2, 3, 5, 2, 3])
    expect(beside[0, 0.0502303, 0, 1, 1.0004]).to eq([5, 2, 2, 2])
    expect(beside[nil, 1234.5]).to eq([2])
  end

  it "are two for values that differ by as much, and otherwise as many as it takes" do
    apart = ->(*values) { described_class.decimals_apart(values) }

    expect([apart[57.0653, 70], apart[29.9991, 30], apart[167.0165, 167.0198], apart[167.0151, 167.0249]]).to eq([2, 3, 3, 3])
    expect([apart[30, 30], apart[], apart[1.2e-12, 0]]).to eq([2, 2, 2])
  end
end
