# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::Columns do
  subject(:chart) { described_class.new({ a: [3, 1], b: [-1, -0.5], c: [nil, 2] }) }

  it "draws each value up or down from zero, and nothing for a missing one", :aggregate_failures do
    expect(chart.above).to eq("M13.17,0.0h7.0V75.0h-7.0z")
    expect(chart.below).to eq("M46.5,75.0h7.0V100.0h-7.0z")
  end

  it "marks the second value of each, where there is one", :aggregate_failures do
    expect(chart.marks).to eq("M12.17,50.0h9.0M45.5,87.5h9.0M78.83,25.0h9.0")
    expect(described_class.new({ a: [3], b: [-1] }).marks).to eq("")
  end
end
