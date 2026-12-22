# frozen_string_literal: true

require "rails_helper"

RSpec.describe Corrections::IndexPage do
  let(:index) { described_class::Index.new(name: "S&P 500", symbol: "^GSPC", result: nil) }

  def median(*days)
    index.median_days(days.map { |count| instance_double(Assets::CorrectionsService::Correction, days_to_high: count) })
  end

  it "takes the middle time to get back, or halfway between the two middle ones" do
    expect([median(30, 10, 21), median(40, 10, 21, 30)]).to eq([21, 25.5])
  end

  it "counts a fall that isn't back at its high as the longest, and has no figure until half of them are", :aggregate_failures do
    expect(median(10, nil, 20)).to eq(20)
    expect([median(10, 20, nil, nil), median(nil, 10, nil), median]).to eq([nil, nil, nil])
  end
end
