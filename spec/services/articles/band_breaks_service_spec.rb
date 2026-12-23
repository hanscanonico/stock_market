# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::BandBreaksService do
  subject(:result) { described_class.call(symbol: "^GSPC", since: 2024) }

  let(:index) { create(:index, symbol: "^GSPC", name: "S&P 500") }
  let(:sessions) { (Date.new(2023, 11, 1)..).lazy.select(&:on_weekday?).first(230) }

  # Flat at 100 and 101 in turn, except for the closes given by session.
  def seed(closes = {}, count: 230)
    seed_asset_values(index, sessions.first(count)) { |_date, i| { close: closes.fetch(i, 100 + (i % 2)) } }
  end

  it "compares the first close outside each band with every session of the period", :aggregate_failures do
    # The second close below, right after the first, is not a new case.
    seed({ 60 => 90, 61 => 80, 100 => 110, 160 => 121 })

    expect(result.outcomes.transform_values(&:cases)).to eq(any: 127, lower: 1, upper: 2)
    expect(result.outcomes[:lower].medians).to all(be_within(0.01).of(11.11))
    expect(result.outcomes[:upper].medians).to match([be_within(0.01).of(-13.22), be_within(0.01).of(-3.68)])
    expect(result.outcomes.transform_values { |outcome| outcome.share_higher.round }).to include(lower: 100, upper: 0)
  end

  it "covers the sessions from the first of the year to the last with 60 more after it" do
    seed({ 60 => 90, 100 => 110 })

    expect(result).to have_attributes(from: Date.new(2024, 1, 1), to: sessions[169])
  end

  it "has nothing to show without the index, or without a close outside each band", :aggregate_failures do
    expect(described_class.call(symbol: "^GSPC", since: 2024)).to be_nil
    seed({ 60 => 90 })
    expect(described_class.call(symbol: "^GSPC", since: 2024)).to be_nil
  end
end
