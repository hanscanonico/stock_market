# frozen_string_literal: true

require "rails_helper"

RSpec.describe LatestSessions::IndexPage do
  it "starts the S&P 500 on the day it took its present form" do
    dates = (Date.new(1956, 12, 3)..Date.new(1958, 4, 1)).select(&:on_weekday?)
    seed_asset_values(create(:index, symbol: "^GSPC"), dates)

    expect(described_class.build(locale: :en).markets.map(&:first_date)).to eq([Date.new(1957, 3, 4)])
  end
end
