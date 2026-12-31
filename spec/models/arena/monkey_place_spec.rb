# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::MonkeyPlace do
  def place(beaten) = described_class.new(beaten: beaten)

  it "never says it beat more than it did", :aggregate_failures do
    expect(place(979).share).to eq(97)
    expect(place(950).share).to eq(95)
    expect(place(10)).to have_attributes(share: 1, share_precision: 0)
  end

  it "keeps a tenth below 1%, where it isn't none" do
    expect([place(5), place(9)]).to all(have_attributes(share_precision: 1))
    expect(place(9).share).to eq(0.9)
  end

  it "says if it beat all or none", :aggregate_failures do
    expect([1000, 999, 1, 0].map { |beaten| place(beaten).standing }).to eq(%i[all some some none])
  end

  it "calls a place hard to explain by luck only outside the 5% and 95% lines" do
    expect([1000, 951, 950, 51, 50, 0].map { |beaten| place(beaten).verdict })
      .to eq(%i[above above within within below below])
  end

  it "averages places, and has none without them", :aggregate_failures do
    expect(described_class.average([place(400), place(331)])).to eq(place(366))
    expect(described_class.average([])).to be_nil
  end
end
