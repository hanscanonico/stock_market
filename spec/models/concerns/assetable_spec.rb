# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assetable do
  it "reads the prices of its asset" do
    price = create(:stock_value)

    expect(price.asset.assetable.asset_values).to eq([price])
  end
end
