# frozen_string_literal: true

require "rails_helper"

RSpec.describe ExponentialSmoothing do
  def ema(values, period)
    Class.new { include ExponentialSmoothing }.new.send(:ema, values, period)
  end

  it "starts at the mean of the first values, then weighs each new one by 2 / (period + 1)" do
    expect(ema([1, 2, 3, 6, 8, 5], 4)).to eq([nil, nil, nil, 3.0, 5.0, 5.0])
  end

  it "starts after the leading blanks" do
    expect(ema([nil, nil, 1, 2, 3, 4], 3)).to eq([nil, nil, nil, nil, 2.0, 3.0])
  end

  it "counts a later blank as zero" do
    expect(ema([1, 2, 3, nil, 4], 3)).to eq([nil, nil, 2.0, 1.0, 2.5])
  end

  it "needs as many values as the period", :aggregate_failures do
    expect(ema([1, 2, 3], 3)).to eq([nil, nil, 2.0])
    expect(ema([1, 2], 3)).to eq([nil, nil])
    expect(ema([nil, 1, 2], 3)).to eq([nil, nil, nil])
    expect(ema([nil, nil], 1)).to eq([nil, nil])
    expect(ema([], 3)).to eq([])
  end
end
