# frozen_string_literal: true

require "rails_helper"

RSpec.describe CrossEmailTally do
  include ActiveSupport::Testing::TimeHelpers

  let(:today) { Date.new(2026, 3, 10) }

  before { travel_to(Time.zone.local(2026, 3, 10, 12)) }

  def tally(event, count, day: today) = described_class.create!(day: day, event: event, count: count)
  def counts = described_class.order(:day, :event).pluck(:day, :event, :count)

  describe ".record" do
    it "counts each event of each day", :aggregate_failures do
      2.times { described_class.record("sent") }
      described_class.record("requested")
      travel(1.day) { described_class.record("sent") }

      expect(counts).to eq([[today, "requested", 1], [today, "sent", 2], [today + 1, "sent", 1]])
    end

    it "refuses an event it doesn't know", :aggregate_failures do
      expect { described_class.record("opened") }.to raise_error(ArgumentError, /opened/)
      expect(described_class.count).to eq(0)
    end
  end

  describe "the day's allowances" do
    it "counts the confirmations and the emails at a cross apart, today only", :aggregate_failures do
      tally("requested", 10)
      tally("sent", 5)
      tally("confirmed", 20)
      tally("sent", 40, day: today - 1)

      expect(described_class.confirmations_left_today).to eq(described_class::CONFIRMATIONS_PER_DAY - 10)
      expect(described_class.crosses_left_today).to eq(described_class::CROSSES_PER_DAY - 5)
    end

    it "keeps every email at a cross for the sends, however many confirmations went", :aggregate_failures do
      tally("requested", described_class::CONFIRMATIONS_PER_DAY)

      expect(described_class.confirmations_left_today).to eq(0)
      expect(described_class.crosses_left_today).to eq(described_class::CROSSES_PER_DAY)
    end

    it "leaves one just under each limit, and none at it or past it", :aggregate_failures do
      tally("sent", described_class::CROSSES_PER_DAY - 1)
      expect(described_class.crosses_left_today).to eq(1)
      described_class.record("sent")
      expect(described_class.crosses_left_today).to eq(0)
      described_class.record("sent")
      expect(described_class.crosses_left_today).to eq(0)
    end
  end

  describe ".by_day" do
    it "gives every event of each day, newest day first" do
      tally("requested", 4, day: today - 2)
      tally("sent", 1, day: today - 2)
      tally("confirmed", 2)

      expect(described_class.by_day.to_a).to eq(
        [[today, { "requested" => 0, "confirmed" => 2, "stopped" => 0, "sent" => 0, "renewed" => 0 }],
         [today - 2, { "requested" => 4, "confirmed" => 0, "stopped" => 0, "sent" => 1, "renewed" => 0 }]]
      )
    end

    it "keeps to the days asked for" do
      tally("sent", 1, day: today - 40)
      tally("sent", 2, day: today - 3)

      expect(described_class.since(today - 30).by_day.keys).to eq([today - 3])
    end
  end
end
