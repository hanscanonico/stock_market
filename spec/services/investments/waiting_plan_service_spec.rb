# frozen_string_literal: true

require "rails_helper"

RSpec.describe Investments::WaitingPlanService do
  let(:bar) { Struct.new(:date, :close) }

  def day(number) = Date.new(2026, 1, number)

  # +closes+ and +payments+ by day of the month.
  def holding(closes, payments)
    bars = closes.map { |number, close| bar.new(day(number), close.to_d) }
    described_class.call(bars: bars, dates: payments.map { day(it) }, amount: 90)
  end

  it "puts all that has waited in at the first close 10% below the highest", :aggregate_failures do
    held = holding({ 5 => 100, 6 => 91, 7 => 90, 8 => 80 }, [5, 6])

    expect(held).to have_attributes(shares: 2, cash: 0)
    expect(held.worth(120)).to eq(240)
  end

  it "buys as the plan does for as long as the price stays there" do
    expect(holding({ 5 => 100, 6 => 90, 7 => 45, 8 => 60 }, [5, 7, 8])).to have_attributes(shares: 1 + 2 + 1.5, cash: 0)
  end

  it "keeps what no fall has taken", :aggregate_failures do
    held = holding({ 5 => 100, 6 => 90, 7 => 110, 8 => 105 }, [5, 7, 8])

    expect(held).to have_attributes(shares: 1, cash: 180)
    expect(held.worth(105)).to eq(285)
  end

  it "buys nothing at a close of zero, which the source gives some coins" do
    expect(holding({ 5 => 100, 6 => 0, 7 => 90 }, [5])).to have_attributes(shares: 1, cash: 0)
  end

  it "counts the fall from a high reached before the first payment" do
    expect(holding({ 2 => 200, 5 => 180 }, [5])).to have_attributes(shares: 0.5, cash: 0)
  end

  it "counts a payment made while the exchange is closed at the close before it", :aggregate_failures do
    expect(holding({ 1 => 100, 2 => 90, 5 => 100 }, [3])).to have_attributes(shares: 1, cash: 0)
    expect(holding({ 1 => 100, 2 => 90 }, [3])).to have_attributes(shares: 1, cash: 0)
  end
end
