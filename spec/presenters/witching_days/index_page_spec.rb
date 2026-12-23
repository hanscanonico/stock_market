# frozen_string_literal: true

require "rails_helper"

RSpec.describe WitchingDays::IndexPage do
  it "reads New York from 1990, and Paris from its first full year of volumes" do
    sessions = (Date.new(2004, 11, 1)..Date.new(2005, 4, 1)).select(&:on_weekday?)
    %w[^GSPC ^FCHI].each { |symbol| seed_asset_values(create(:index, symbol: symbol), sessions) { { close: 100.0, volume: 100 } } }

    days = described_class.build(locale: :en).markets.to_h { |market| [market.key, market.days.map { |day| day.date.iso8601 }] }
    expect(days).to eq("new_york" => %w[2004-12-17 2005-03-18], "paris" => %w[2005-03-18])
  end
end
