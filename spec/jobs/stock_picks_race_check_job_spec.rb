# frozen_string_literal: true

require "rails_helper"
require "fugit"

RSpec.describe StockPicksRaceCheckJob do
  include ActiveSupport::Testing::TimeHelpers

  let(:messages) { [] }

  before do
    allow(Sentry).to receive(:initialized?).and_return(true)
    allow(Sentry).to receive(:capture_message) { |message, **| messages << message }
  end

  def alerts_on(day)
    messages.clear
    travel_to(day)
    described_class.perform_now
    messages.map { it.delete_prefix("StockPicksRaceCheckJob: the stock picks race needs ") }
  end

  it "stays quiet outside its two seasons" do
    expect(alerts_on(Date.new(2027, 6, 1))).to be_empty
  end

  context "without the coming year's lists" do
    before { allow(StockPicksRaces).to receive(:race?).and_return(false) }

    it "asks for them from December 15 to the year's end", :aggregate_failures do
      expect(alerts_on(Date.new(2027, 12, 14))).to be_empty
      expect(alerts_on(Date.new(2027, 12, 15))).to eq(["the lists of 2028"])
      expect(alerts_on(Date.new(2027, 12, 31))).to eq(["the lists of 2028"])
    end
  end

  context "with the coming year's lists" do
    before { allow(StockPicksRaces).to receive(:race?).and_return(true) }

    it "stays quiet in December" do
      expect(alerts_on(Date.new(2027, 12, 20))).to be_empty
    end
  end

  context "with the S&P 500's members stated at the end of 2026 only" do
    before { stub_const("Sp500::MEMBERS_ON", Date.new(2026, 12, 31)) }

    it "asks for those at the end of 2027 from January 2 to 15, once the year is over", :aggregate_failures do
      expect(alerts_on(Date.new(2027, 1, 2))).to be_empty
      expect(alerts_on(Date.new(2028, 1, 1))).to be_empty
      expect(alerts_on(Date.new(2028, 1, 2))).to eq(["the S&P 500's members at the end of 2027"])
      expect(alerts_on(Date.new(2028, 1, 15))).to eq(["the S&P 500's members at the end of 2027"])
      expect(alerts_on(Date.new(2028, 1, 16))).to be_empty
    end
  end

  it "runs from December 15 to 31 and from January 2 to 15" do
    schedule = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/recurring.yml")).deep_symbolize_keys
    crons = schedule.fetch(:production).values.select { it[:class] == described_class.name }
                    .map { Fugit::Cron.parse(it[:schedule]) }
    runs = (Date.new(2027, 11, 1)..Date.new(2028, 2, 28)).select do |day|
      crons.any? { it.match?(Time.utc(day.year, day.month, day.day, 6, 35)) }
    end

    expect(runs).to eq([*Date.new(2027, 12, 15)..Date.new(2027, 12, 31), *Date.new(2028, 1, 2)..Date.new(2028, 1, 15)])
  end
end
