# frozen_string_literal: true

require "rails_helper"
require "fugit"

RSpec.describe StockPicksRaceCheckJob do
  include ActiveSupport::Testing::TimeHelpers

  let(:last) { StockPicksRaces.years.max }

  before do
    allow(Sentry).to receive(:initialized?).and_return(true)
    allow(Sentry).to receive(:capture_message)
  end

  def alert(message)
    ["StockPicksRaceCheckJob: the stock picks race needs #{message}", { level: :error, extra: { file: "stock_picks_races.yml" } }]
  end

  it "says nothing once the coming year's race has its lists and members" do
    travel_to(Date.new(StockPicksRaces.members_year, 12, 20))
    allow(StockPicksRaces).to receive(:race?).and_return(true)
    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
  end

  it "asks for the coming year's lists while there are none" do
    travel_to(Date.new(last, 12, 20))
    allow(StockPicksRaces).to receive(:members_year).and_return(last)
    described_class.perform_now

    expect(Sentry).to have_received(:capture_message).once.with(*alert("the lists of #{last + 1}"))
  end

  it "asks for the members at the year's end until they are brought up to date" do
    travel_to(Date.new(last, 12, 20))
    allow(StockPicksRaces).to receive_messages(race?: true, members_year: last - 1)
    described_class.perform_now

    expect(Sentry).to have_received(:capture_message).once.with(*alert("the members at the end of #{last}"))
  end

  it "runs every day from December 15 only", :aggregate_failures do
    schedule = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/recurring.yml")).deep_symbolize_keys
    cron = Fugit::Cron.parse(schedule.dig(:production, :stock_picks_race_check, :schedule))

    expect(cron.next_time(Time.utc(2027, 6, 1)).to_utc_time.to_date).to eq(Date.new(2027, 12, 15))
    expect(cron.next_time(Time.utc(2027, 12, 31, 12)).to_utc_time.to_date).to eq(Date.new(2028, 12, 15))
  end
end
