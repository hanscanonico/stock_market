# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/migrate/20261222200000_delete_the_misfiled_eqqq_bar")

RSpec.describe DeleteTheMisfiledEqqqBar do
  let(:bars) { { Date.new(2026, 12, 16) => 495.81, Date.new(2026, 12, 17) => 520.55, Date.new(2026, 12, 18) => 669.5423 } }

  def migrate = ActiveRecord::Migration.suppress_messages { described_class.new.up }

  it "deletes that bar alone and puts the asset's price back to the close before" do
    fund = create(:etf, symbol: "EQQQ.L")
    other = create(:stock, symbol: "AIR.PA")
    [fund, other].product(bars.to_a) { |asset, (date, close)| create(:stock_value, asset: asset, date: date, base_price: close, close: close) }

    migrate

    expect(fund.reload).to have_attributes(current_price: 520.55, current_price_date: Date.new(2026, 12, 17),
                                           daily_change_percent: 4.99, asset_values_count: 2)
    expect(other.asset_values.count).to eq(3)
  end

  it "does nothing without the asset" do
    expect { migrate }.not_to raise_error
  end
end
