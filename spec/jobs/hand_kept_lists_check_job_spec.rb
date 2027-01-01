# frozen_string_literal: true

require "rails_helper"

RSpec.describe HandKeptListsCheckJob do
  include ActiveSupport::Testing::TimeHelpers

  let(:alerts) { [] }

  before do
    allow(Sentry).to receive(:initialized?).and_return(true)
    allow(Sentry).to receive(:capture_message) do |message, extra: nil, **|
      alerts << [message.delete_prefix("HandKeptListsCheckJob: "), extra]
    end
  end

  def alerts_on(day, list = "")
    alerts.clear
    travel_to(day)
    described_class.perform_now
    alerts.select { |message, _| message.start_with?(list) }
  end

  def alert(list, need, date, file)
    [["#{list} needs #{need}", { date: date, file: file }]]
  end

  it "stays quiet on 2027-01-01 with the lists as they are" do
    expect(alerts_on(Date.new(2027, 1, 1))).to be_empty
  end

  { "FedMeetings" => "app/models/fed_meetings.rb", "EcbMeetings" => "app/models/ecb_meetings.rb" }.each do |bank, file|
    context "with #{bank}" do
      def decisions(days) = RateDecision.list({ 2030 => days }, before: 4.0)

      it "asks for a decision's rate from the second morning, a full day after its afternoon", :aggregate_failures do
        stub_const("#{bank}::ALL", decisions("03-20" => nil, "12-11" => nil))

        expect(alerts_on(Date.new(2030, 3, 21), "#{bank} ")).to be_empty
        expect(alerts_on(Date.new(2030, 3, 22), "#{bank} ")).to eq(alert(bank, "a decision's rate", "2030-03-20", file))
      end

      it "stays quiet once the rate is in" do
        stub_const("#{bank}::ALL", decisions("03-20" => 4.0, "12-11" => nil))

        expect(alerts_on(Date.new(2030, 3, 22), "#{bank} ")).to be_empty
      end

      it "asks for the next calendar 120 days before the last meeting, before October puts the next year on the dates page",
         :aggregate_failures do
        stub_const("#{bank}::ALL", decisions("03-20" => 4.0, "11-20" => nil))

        expect(alerts_on(Date.new(2030, 7, 22), "#{bank} ")).to be_empty
        expect(alerts_on(Date.new(2030, 7, 23), "#{bank} ")).to eq(alert(bank, "the next calendar", "2030-11-20", file))
      end
    end
  end

  { "CentralBankers::FED" => "app/models/central_bankers.rb", "CentralBankers::ECB" => "app/models/central_bankers.rb",
    "Presidencies::UNITED_STATES" => "app/models/presidencies.rb", "Presidencies::FRANCE" => "app/models/presidencies.rb" }.each do |list, file|
    it "asks #{list} for whoever takes office on the day the last term ends", :aggregate_failures do
      stub_const(list, Presidencies.list([["Someone", Date.new(2026, 5, 22)]], Date.new(2030, 5, 22)))

      expect(alerts_on(Date.new(2030, 5, 21), "#{list} ")).to be_empty
      expect(alerts_on(Date.new(2030, 5, 22), "#{list} ")).to eq(alert(list, "whoever took office", "2030-05-22", file))
    end
  end

  { "NewYorkSession" => "app/models/new_york_session.rb", "ParisSession" => "app/models/paris_session.rb" }.each do |session, file|
    it "asks #{session} for the next calendar 30 days before the last day it knows", :aggregate_failures do
      stub_const("#{session}::LAST_KNOWN_DAY", Date.new(2030, 12, 31))

      expect(alerts_on(Date.new(2030, 11, 30), "#{session} ")).to be_empty
      expect(alerts_on(Date.new(2030, 12, 1), "#{session} ")).to eq(alert(session, "the next calendar", "2030-12-31", file))
    end
  end

  {
    "a check just before the review of March 2026" => %w[2026-03-22 2026-03-23 2026-03-24],
    "a check on the day a review takes effect" => %w[2026-03-23 2026-06-22 2026-06-23],
    "a check after the year's last review" => %w[2026-12-22 2027-03-22 2027-03-23]
  }.each do |check, (checked, review, asked)|
    it "asks for the CAC 40's members the day after the next review takes effect, from #{check}", :aggregate_failures do
      stub_const("Cac40::CHECKED_ON", Date.iso8601(checked))

      expect(alerts_on(Date.iso8601(review), "Cac40 ")).to be_empty
      expect(alerts_on(Date.iso8601(asked), "Cac40 "))
        .to eq(alert("Cac40", "its members after Euronext's review", review, "config/cac_40.yml"))
    end
  end

  it "asks for the largest US funds six months after their last check", :aggregate_failures do
    stub_const("LargestUsEtfs::CHECKED_ON", Date.new(2030, 1, 10))

    expect(alerts_on(Date.new(2030, 7, 9), "LargestUsEtfs ")).to be_empty
    expect(alerts_on(Date.new(2030, 7, 10), "LargestUsEtfs "))
      .to eq(alert("LargestUsEtfs", "its funds checked again", "2030-01-10", "config/largest_us_etfs.yml"))
  end

  it "asks for the banks' next outlooks from December 15 of the year of the newest", :aggregate_failures do
    allow(WallStreetTargets).to receive(:newest_outlook).and_return(WallStreetTargets::Outlook.new(year: 2030, targets: []))

    expect(alerts_on(Date.new(2030, 12, 14), "WallStreetTargets ")).to be_empty
    expect(alerts_on(Date.new(2030, 12, 15), "WallStreetTargets "))
      .to eq(alert("WallStreetTargets", "the outlooks for the next year", "2030-12-15", "config/wall_street_forecasts.yml"))
  end

  it "asks for the Super Bowl's winner and next game the day after the game", :aggregate_failures do
    stub_const("SuperBowlWinners::NEXT_GAME", Date.new(2030, 2, 10))

    expect(alerts_on(Date.new(2030, 2, 10), "SuperBowlWinners ")).to be_empty
    expect(alerts_on(Date.new(2030, 2, 11), "SuperBowlWinners "))
      .to eq(alert("SuperBowlWinners", "the winner and the next game", "2030-02-10", "app/models/super_bowl_winners.rb"))
  end

  it "runs every morning at 06:45 UTC" do
    schedule = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/recurring.yml")).fetch("production")

    expect(schedule.values.select { it["class"] == described_class.name }.pluck("schedule")).to eq(["45 6 * * *"])
  end
end
