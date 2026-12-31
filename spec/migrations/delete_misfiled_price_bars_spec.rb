# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/migrate/20261221000001_delete_misfiled_price_bars")

RSpec.describe DeleteMisfiledPriceBars do
  # Excluded before their first import, so no bar of those days was ever stored.
  let(:never_stored) { %w[HUBB STLAP.PA SU LNG ING UBS] }
  let(:deleted_since) { %w[EQQQ.L AVB VIV.PA] }

  it "covers every day configured by then that was ever stored" do
    configured = SymbolsNames::MisfiledBars::RANGES.except(*never_stored, *deleted_since).transform_values do |(days)|
      [days.begin&.iso8601 || "-infinity", days.end.iso8601]
    end

    expect(described_class::DAYS).to eq(configured)
  end

  it "deletes the misfiled bars alone and recounts the asset's bars" do
    atos = create(:stock, symbol: "ATO.PA")
    other = create(:stock, symbol: "AIR.PA")
    days = [Date.new(2024, 11, 11), Date.new(2024, 11, 12), Date.new(2024, 12, 5), Date.new(2024, 12, 6)]
    [atos, other].product(days) { |asset, date| create(:stock_value, asset: asset, date: date) }

    ActiveRecord::Migration.suppress_messages { described_class.new.up }

    aggregate_failures do
      expect(atos.asset_values.order(:date).pluck(:date)).to eq([days.first, days.last])
      expect(atos.reload.asset_values_count).to eq(2)
      expect(other.asset_values.count).to eq(4)
    end
  end
end
