# frozen_string_literal: true

require "rails_helper"

RSpec.describe MarketHolidays::AroundService do
  include ActiveSupport::Testing::TimeHelpers

  # A hole on Wednesday, March 11, and Christmas 2020 shut with its eve, beside the closing days of 2020.
  let(:shut) do
    %w[2019-12-25 2020-01-01 2020-01-20 2020-02-17 2020-03-11 2020-04-10 2020-05-25 2020-07-03 2020-09-07 2020-11-26
       2020-12-24 2020-12-25]
  end
  # Around Martin Luther King Jr. Day (a Monday), Good Friday and Thanksgiving (a Thursday).
  let(:changes) do
    { "2020-01-17" => 1.02, "2020-01-21" => 0.99, "2020-04-09" => 0.98, "2020-04-13" => 1.03, "2020-11-25" => 1.01,
      "2020-11-27" => 1.01, "2020-06-01" => 1.05 }
  end

  before do
    travel_to(Time.utc(2021, 1, 5, 12))
    seed_holiday_market(Date.new(2019, 12, 2)..Date.new(2020, 12, 31), shut: shut, changes: changes)
  end

  def result = described_class.call
  def around(holiday) = result.cases.select { it.holiday == holiday }.sole.then { [it.before.round(2), it.after.round(2)] }

  it "finds the weekdays without a close on the dates of the rules, not a close merely missing", :aggregate_failures do
    expect(result.cases.map { [it.holiday, it.date.iso8601] }).to eq(
      [[:christmas, "2019-12-25"], [:new_year, "2020-01-01"], [:martin_luther_king, "2020-01-20"],
       [:presidents, "2020-02-17"], [:good_friday, "2020-04-10"], [:memorial, "2020-05-25"],
       [:independence, "2020-07-03"], [:labor, "2020-09-07"], [:thanksgiving, "2020-11-26"]]
    )
    expect(result.left_out).to eq([[:christmas, Date.new(2020, 12, 25)]])
    expect(result).to have_attributes(first_date: Date.new(2019, 12, 25), as_of: Date.new(2020, 12, 31))
  end

  it "takes the change of the session before and of the session after each", :aggregate_failures do
    expect(around(:martin_luther_king)).to eq([2.0, -1.0])
    expect(around(:good_friday)).to eq([-2.0, 3.0])
    expect(around(:thanksgiving)).to eq([1.0, 1.0])
    expect(around(:labor)).to eq([0.0, 0.0])
  end

  it "counts the rises of each side and period, beside every session", :aggregate_failures do
    expect(result.outcome(:all, :before)).to have_attributes(rises: 2, total: 9)
    expect(result.outcome(:all, :after)).to have_attributes(rises: 2, total: 9)
    expect(result.outcome(:late, :before, :good_friday)).to have_attributes(rises: 0, total: 1)
    expect(result.outcome(:early, :before).total).to eq(0)
    expect(result.any[:all]).to have_attributes(rises: 5, total: result.any[:late].total)
    expect(result.chance.share).to be_between(0, 100)
  end

  context "with two sessions before the first closing day, and a rule date that traded" do
    before do
      Asset.find_by(symbol: "^GSPC").destroy!
      seed_holiday_market(Date.new(2020, 1, 16)..Date.new(2020, 2, 28), shut: %w[2020-01-20])
    end

    it "counts the closing day, and never the date the exchange traded" do
      expect(result.cases.map(&:holiday)).to eq([:martin_luther_king])
    end
  end
end
