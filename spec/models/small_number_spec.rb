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
end
