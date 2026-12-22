# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena::Assets" do
  it "lists what a strategy may trade, by name and symbol" do
    create(:stock, symbol: "ZED", name: "Zed", asset_values_count: 2)
    create(:etf, symbol: "ABC", name: "Abc fund", asset_values_count: 2)
    create(:foreign_exchange, symbol: "EURUSD=X", asset_values_count: 2)
    create(:stock, symbol: "NEW", asset_values_count: 1)

    get arena_assets_path(format: :json)

    expect(response.parsed_body).to eq([{ "value" => "ABC", "text" => "Abc fund (ABC)" },
                                        { "value" => "ZED", "text" => "Zed (ZED)" }])
  end
end
