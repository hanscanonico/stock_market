# frozen_string_literal: true

require "rails_helper"

RSpec.describe RateDecision do
  let(:list) { described_class.list({ 2025 => { "12-10" => 3.0 }, 2026 => { "01-28" => 3.0, "03-18" => 2.75, "04-29" => nil, "06-17" => 3.0 } }, before: 2.5) }

  it "tells a hike, a hold and a cut from the decision before", :aggregate_failures do
    expect(list.map(&:kind).first(3)).to eq(%i[raised held cut])
    expect(list.first).to have_attributes(date: Date.new(2025, 12, 10), rate: 3.0, previous: 2.5)
  end

  it "says nothing of a decision that isn't known yet, nor of the one after it" do
    expect(list.map(&:kind).last(2)).to eq([nil, nil])
  end
end
