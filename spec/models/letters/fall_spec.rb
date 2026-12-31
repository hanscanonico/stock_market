# frozen_string_literal: true

require "rails_helper"

RSpec.describe Letters::Fall do
  include ActiveSupport::Testing::TimeHelpers

  let(:monday) { Date.new(2026, 3, 2) }

  describe "#entered_on" do
    it "gives the first close of the last fall past its line, for each size", :aggregate_failures do
      dates = seed_sp500(monday, 100, 95, 90, 85, 80, 82)

      expect(described_class.new(10).entered_on).to eq(dates[2])
      expect(described_class.new(20).entered_on).to eq(dates[4])
    end

    it "gives none before any fall" do
      seed_sp500(monday, 100, 95, 91)

      expect(described_class.new(10).entered_on).to be_nil
    end
  end

  describe "#line" do
    it "gives the highest close that would start a fall from the high since the last one", :aggregate_failures do
      seed_sp500(monday, 100, 75, 100, 120, 115)

      expect(described_class.new(10).line).to eq(108)
      expect(described_class.new(20)).to have_attributes(line: 96, under_way?: false)
    end

    it "gives none while a fall is under way", :aggregate_failures do
      seed_sp500(monday, 100, 89)

      expect(described_class.new(10)).to have_attributes(line: nil, under_way?: true)
    end
  end

  describe ".last_close_on" do
    def at(time) = described_class.last_close_on(Time.find_zone("America/New_York").parse(time))

    it "gives the day before while a session hasn't closed", :aggregate_failures do
      expect(at("2027-03-03 15:59")).to eq(Date.new(2027, 3, 2))
      expect(at("2027-03-03 16:00")).to eq(Date.new(2027, 3, 3))
    end

    it "skips weekends and holidays", :aggregate_failures do
      expect(at("2027-03-01 09:00")).to eq(Date.new(2027, 2, 26))
      expect(at("2027-01-19 10:00")).to eq(Date.new(2027, 1, 15))
    end
  end
end
