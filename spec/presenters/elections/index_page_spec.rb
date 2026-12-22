# frozen_string_literal: true

require "rails_helper"

RSpec.describe Elections::IndexPage do
  it "lists the newest election first" do
    days = (Date.new(2016, 9, 1)..Date.new(2022, 5, 2)).select { |date| date.wday.between?(1, 5) }
    seed_asset_values(create(:index, symbol: "^FCHI"), days) { { open: 100, close: 100 } }

    expect(described_class.build.tables.map { |table| table.changes.keys }).to all(eq([2022, 2017]))
  end
end
