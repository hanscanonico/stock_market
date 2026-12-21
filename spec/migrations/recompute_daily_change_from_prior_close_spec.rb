# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/migrate/20261221224500_recompute_daily_change_from_prior_close")

RSpec.describe RecomputeDailyChangeFromPriorClose do
  def migrate = ActiveRecord::Migration.suppress_messages { described_class.new.up }

  it "stores the change since the previous close, as a sync would" do
    stock = create(:stock)
    seed_asset_values(stock, [3.days.ago.to_date, 2.days.ago.to_date, 1.day.ago.to_date]) do |_date, i|
      { open: 100.0, close: [50.0, 90.0, 93.0][i] }
    end
    synced_change = stock.reload.daily_change_percent
    stock.update!(daily_change_percent: -7.0)

    migrate

    expect(stock.reload.daily_change_percent).to eq(3.33).and eq(synced_change)
  end

  it "clears the change of an asset with a single close" do
    stock = create(:stock)
    create(:stock_value, asset: stock, date: 1.day.ago.to_date)
    stock.update!(daily_change_percent: 5.0)

    migrate

    expect(stock.reload.daily_change_percent).to be_nil
  end
end
