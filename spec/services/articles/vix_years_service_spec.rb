# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::VixYearsService do
  include ActiveSupport::Testing::TimeHelpers

  let(:last_year) { 2025 }
  let(:sessions) { (Date.new(last_year, 11, 2)..Date.new(last_year + 1, 1, 8)).select(&:on_weekday?) }
  # The index stays flat for a month, then moves by 2% every day.
  let(:closes) { sessions.map.with_index { |_, i| i <= 25 ? 100.0 : 100 * (1.02**(i - 25)) } }
  let(:levels) { sessions.map.with_index { |_, i| { 5 => 45.0 }.fetch(i, i < 10 ? 10.0 : 30.0) } }

  # The service reads no close dated after today.
  before { travel_to(sessions.last) }

  def seed(symbol, values, dates = sessions)
    closes = dates.zip(values).to_h
    seed_asset_values(create(:index, symbol: symbol), dates) { |date, _i| { open: closes[date], close: closes[date] } }
  end

  # The volatility of the 21 sessions after a close, of which +moves+ are 2% moves.
  def volatility(moves) = Math.log(1.02) * Math.sqrt(moves * 252 / 21.0) * 100
  def mean(values) = values.sum / values.size

  context "with both histories" do
    before do
      seed("^VIX", levels)
      seed("^GSPC", closes)
    end

    let(:measured) { sessions.size - 21 }
    let(:followed) { Array.new(measured) { |i| volatility((i + 21 - 25).clamp(0, 21)) } }

    it "averages the VIX of each year, and the volatility of the 21 sessions after each of its closes", :aggregate_failures do
      result = described_class.call
      full, current = result.rows
      in_full = sessions.count { |date| date.year == last_year }

      expect(result.rows.map(&:year)).to eq([last_year, last_year + 1])
      expect(full.average).to be_within(0.001).of(mean(levels.first(in_full)))
      expect(full.followed).to be_within(0.001).of(mean(followed))
      expect(full).to have_attributes(highest: 45)
      expect(current).to have_attributes(average: 30, highest: 30, followed: nil)
    end

    it "compares only the days whose next 21 sessions are known", :aggregate_failures do
      result = described_class.call
      higher = levels.first(measured).zip(followed).count { |level, volatility| level > volatility }

      expect(result.average).to be_within(0.001).of(mean(levels.first(measured)))
      expect(result.followed).to be_within(0.001).of(mean(followed))
      expect(result.higher_share).to be_within(0.001).of(100.0 * higher / measured)
      expect(result.higher_share).to be_between(1, 99)
      expect(result.as_of).to eq(sessions.last)
    end
  end

  it "leaves out a VIX close on a day the index didn't trade", :aggregate_failures do
    seed("^VIX", levels)
    seed("^GSPC", closes.drop(1), sessions.drop(1))

    expect(described_class.call.average).to be_within(0.001).of(mean(levels[1..(sessions.size - 22)]))
  end

  it "has no answer without both histories, or before 21 sessions have followed", :aggregate_failures do
    seed("^VIX", levels)
    expect(described_class.call).to be_nil

    seed("^GSPC", closes.first(21), sessions.first(21))
    expect(described_class.call).to be_nil
  end
end
