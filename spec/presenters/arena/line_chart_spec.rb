# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::LineChart do
  it "gives the days as dates, which the browser writes" do
    expect(described_class.payload([Date.new(2026, 12, 1)], [])).to eq(labels: ["2026-12-01"], datasets: [])
  end

  it "takes the days of a stored test as they are" do
    expect(described_class.payload(["2026-12-01"], [])).to eq(labels: ["2026-12-01"], datasets: [])
  end
end
