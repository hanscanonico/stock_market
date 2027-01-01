# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena::Assets" do
  it "lists what a strategy may trade, by symbol and name" do
    create(:stock, symbol: "ZED", name: "Zed", asset_values_count: 2)
    create(:etf, symbol: "ABC", name: "Abc fund", asset_values_count: 2)
    create(:foreign_exchange, symbol: "EURUSD=X", asset_values_count: 2)
    create(:stock, symbol: "NEW", asset_values_count: 1)

    get arena_assets_path(format: :json)

    expect(response.parsed_body).to eq([{ "value" => "ABC", "text" => "ABC (Abc fund)" },
                                        { "value" => "ZED", "text" => "ZED (Zed)" }])
    expect(response.headers["Cache-Control"]).to eq("max-age=3600, private")
  end

  it "lists what a rule may read, those no strategy trades too" do
    create(:foreign_exchange, symbol: "EURUSD=X", name: "Euro", asset_values_count: 2)
    create(:asset, symbol: "^VIX", name: "CBOE Volatility Index", assetable: build(:assets_index), asset_values_count: 2)
    create(:asset, symbol: "^GONE", assetable: build(:assets_index), asset_values_count: 1)

    get arena_assets_path(format: :json, watched: 1)

    expect(response.parsed_body.pluck("value")).to contain_exactly("EURUSD=X", "^VIX")
  end
end
