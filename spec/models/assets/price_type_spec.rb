# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::PriceType do
  def stored(price) = described_class.new.cast(price)

  it "keeps four decimals from one unit up", :aggregate_failures do
    expect(stored(341.540008)).to eq(BigDecimal("341.54"))
    expect(stored(1.00005)).to eq(BigDecimal("1.0001"))
    expect(stored("12.34567")).to eq(BigDecimal("12.3457"))
  end

  it "keeps six significant digits below", :aggregate_failures do
    expect(stored(0.861234567)).to eq(BigDecimal("0.861235"))
    expect(stored(0.0502303149)).to eq(BigDecimal("0.0502303"))
    expect(stored(0.0031573253)).to eq(BigDecimal("0.00315733"))
    expect(stored(0.00004)).to eq(BigDecimal("0.00004"))
  end

  it "leaves zero and nothing as they are", :aggregate_failures do
    expect(stored(0.0)).to eq(0)
    expect(stored(nil)).to be_nil
  end

  it "gives a day in progress the digits its close will have" do
    expect(Assets::Value.bar_ending_at(0.0031573253, on: Date.new(2026, 12, 25)).close).to eq(BigDecimal("0.00315733"))
  end
end
