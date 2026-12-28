# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceAlerts::ExampleService do
  include ActiveSupport::Testing::TimeHelpers

  let(:days) { NewYorkSession.trading_days(Date.new(2026, 9, 1)..Date.new(2026, 12, 23)).last(described_class::SESSIONS) }

  def share(symbol, volume:, dates: days, dividend_on: nil, **)
    create(:stock, symbol: symbol, **).tap do |stock|
      seed_asset_values(stock, dates) { |date, _| { volume: volume, dividends: date == dividend_on ? 0.5 : 0 } }
    end
  end

  before { travel_to Time.utc(2026, 12, 24, 12) }

  it "takes the most traded US share, with its last three months", :aggregate_failures do
    share("QUIET", volume: 1_000)
    tesla = share("TSLA", volume: 9_000, dates: [days.first - 30, *days])
    share("MC.PA", volume: 99_000, currency: "EUR")

    expect(described_class.call.asset_id).to eq(tesla.id)
    expect(described_class.call.bars).to have_attributes(size: 64, first: [days.first, 95, 105, 100])
  end

  it "prefers a share that everyone knows among the most traded ones" do
    share("SPCX", volume: 9_000)
    tesla = share("TSLA", volume: 1_000)

    expect(described_class.call.asset_id).to eq(tesla.id)
  end

  it "leaves out those that have paid a dividend since, that are new or worth cents" do
    share("PAYER", volume: 9_000, dividend_on: days[10])
    share("CENTS", volume: 99_000).update!(current_price: 0.4)
    share("NEW", volume: 8_000, dates: days.last(63))
    paid_before = share("BEFORE", volume: 1_000, dividend_on: days.first)

    expect(described_class.call.asset_id).to eq(paid_before.id)
  end

  it "finds none without three months of prices" do
    expect(described_class.call).to be_nil
  end
end
