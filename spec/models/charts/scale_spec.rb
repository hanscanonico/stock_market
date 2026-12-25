# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::Scale do
  def heights(values, least: 1) = values.map { |value| described_class.new(values, least: least, height: 100.0).height_of(value) }

  it "puts the highest value at the top of the box and the lowest at the bottom" do
    expect(heights([10, 30, 15])).to eq([100.0, 0.0, 75.0])
  end

  it "keeps values that hardly move around the middle", :aggregate_failures do
    expect(heights([100, 101], least: 10)).to eq([55.0, 45.0])
    expect(heights([5, 5], least: 0)).to eq([50.0, 50.0])
  end
end
