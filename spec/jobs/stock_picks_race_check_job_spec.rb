# frozen_string_literal: true

require "rails_helper"
require "fugit"

RSpec.describe StockPicksRaceCheckJob do
  include ActiveSupport::Testing::TimeHelpers

  before do
    allow(Sentry).to receive(:initialized?).and_return(true)
    allow(Sentry).to receive(:capture_message)
  end

  it "says nothing once the coming year's race has its lists" do
    travel_to(Date.new(StockPicksRaces.years.max - 1, 12, 20))
    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
  end

  it "asks for the coming year's lists while there are none" do
    travel_to(Date.new(StockPicksRaces.years.max, 12, 20))
    described_class.perform_now

    expect(Sentry).to have_received(:capture_message).once.with(
      "StockPicksRaceCheckJob: no stock picks race for #{StockPicksRaces.years.max + 1} yet",
      level: :error, extra: { file: "stock_picks_races.yml" }
    )
  end

  it "runs every day of December only", :aggregate_failures do
    schedule = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/recurring.yml")).deep_symbolize_keys
    cron = Fugit::Cron.parse(schedule.dig(:production, :stock_picks_race_check, :schedule))

    expect(cron.next_time(Time.utc(2027, 6, 1)).to_utc_time.to_date).to eq(Date.new(2027, 12, 1))
    expect(cron.next_time(Time.utc(2027, 12, 31, 12)).to_utc_time.to_date).to eq(Date.new(2028, 12, 1))
  end
end
