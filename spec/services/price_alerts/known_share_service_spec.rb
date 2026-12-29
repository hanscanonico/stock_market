# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceAlerts::KnownShareService do
  include ActiveSupport::Testing::TimeHelpers

  let(:days) { NewYorkSession.trading_days(Date.new(2026, 9, 1)..Date.new(2026, 12, 23)).last(PriceAlerts::Example::SESSIONS) }

  def share(symbol, volume:, dates: days, **)
    create(:stock, symbol: symbol, **).tap { |stock| seed_asset_values(stock, dates) { { volume: volume } } }
  end

  before { travel_to Time.utc(2026, 12, 24, 12) }

  it "takes the most traded US share" do
    share("QUIET", volume: 1_000)
    traded = share("TRADED", volume: 9_000)
    share("MC.PA", volume: 99_000, currency: "EUR")

    expect(described_class.call).to eq(traded.id)
  end

  it "prefers a share that everyone knows among the most traded ones" do
    share("SPCX", volume: 9_000)
    tesla = share("TSLA", volume: 1_000)

    expect(described_class.call).to eq(tesla.id)
  end

  it "leaves out those that are new or worth cents" do
    share("CENTS", volume: 99_000).update!(current_price: 0.4)
    share("NEW", volume: 8_000, dates: days.last(63))
    older = share("OLDER", volume: 1_000)

    expect(described_class.call).to eq(older.id)
  end

  it "finds none without three months of prices" do
    expect(described_class.call).to be_nil
  end
end
