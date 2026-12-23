# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Fall do
  def falls(*values, at_least: 20)
    described_class.all_in(values.each_with_index.map { |value, index| [index, value] }, at_least: at_least)
  end

  it "runs from the last high to the lowest close before that high is reached again" do
    expect(falls(90.0, 100.0, 85.0, 75.0, 95.0, 102.0, 101.0))
      .to eq([described_class.new(high_on: 1, low_on: 3, back_on: 5, change_pct: -25.0, back_pct: 2.0)])
  end

  it "ends on a close equal to the high" do
    expect(falls(100.0, 70.0, 100.0, 110.0).first).to have_attributes(back_on: 2, back_pct: 0.0)
  end

  it "starts on the first day of a flat high, as weekends repeat the close of Friday" do
    expect(falls(90.0, 100.0, 100.0, 100.0, 70.0).first).to have_attributes(high_on: 1, low_on: 4)
  end

  it "has no end while the high isn't reached again" do
    expect(falls(100.0, 70.0, 99.0).first).to have_attributes(low_on: 1, back_on: nil, back_pct: nil)
  end

  it "keeps the falls that go far enough", :aggregate_failures do
    expect(falls(100.0, 80.0, 100.0, 81.0, 100.0).map(&:low_on)).to eq([1])
    expect(falls(100.0, 80.0, 100.0, 81.0, 100.0, at_least: 10).map(&:low_on)).to eq([1, 3])
  end

  it "finds nothing in rising prices or without prices", :aggregate_failures do
    expect(falls(100.0, 101.0, 102.0)).to eq([])
    expect(falls).to eq([])
  end
end
