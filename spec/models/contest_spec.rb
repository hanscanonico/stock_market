# frozen_string_literal: true

require "rails_helper"

RSpec.describe Contest do
  include ActiveSupport::Testing::TimeHelpers

  def new_york(time) = ActiveSupport::TimeZone["America/New_York"].parse(time)

  describe ".first_days" do
    it "leaves out a session whose open is less than an hour away" do
      expect(described_class.first_days(new_york("2027-01-05 08:45")).first).to eq(Date.new(2027, 1, 6))
    end

    it "keeps one whose open is an hour away or more" do
      expect(described_class.first_days(new_york("2027-01-05 08:30")).first).to eq(Date.new(2027, 1, 5))
    end

    it "skips weekends and holidays" do
      days = described_class.first_days(new_york("2027-01-15 20:00"))
      expect(days.first(3)).to eq([Date.new(2027, 1, 19), Date.new(2027, 1, 20), Date.new(2027, 1, 21)])
    end

    it "offers ten sessions" do
      expect(described_class.first_days(new_york("2027-01-05 12:00")).size).to eq(Contest::FIRST_DAYS)
    end
  end

  describe ".default_first_day" do
    it "is the next session for a contest started on a weekend" do
      expect(described_class.default_first_day(new_york("2027-01-02 12:00"))).to eq(Date.new(2027, 1, 4))
    end

    it "leaves the friends of a contest started minutes before the open a day to join" do
      expect(described_class.default_first_day(new_york("2027-01-05 09:20"))).to eq(Date.new(2027, 1, 6))
    end

    it "gives twelve hours' notice at least" do
      expect(described_class.default_first_day(new_york("2027-01-04 21:29"))).to eq(Date.new(2027, 1, 5))
      expect(described_class.default_first_day(new_york("2027-01-04 21:31"))).to eq(Date.new(2027, 1, 6))
    end
  end

  describe ".last_day" do
    it "is the last session before the same day months later" do
      expect(described_class.last_day(Date.new(2027, 1, 4), 1)).to eq(Date.new(2027, 2, 3))
      expect(described_class.last_day(Date.new(2027, 1, 4), 12)).to eq(Date.new(2028, 1, 3))
    end

    it "steps back over a weekend and a holiday" do
      expect(described_class.last_day(Date.new(2027, 2, 1), 1)).to eq(Date.new(2027, 2, 26))
      expect(described_class.last_day(Date.new(2027, 5, 19), 1)).to eq(Date.new(2027, 6, 17))
    end
  end

  describe "#locked?" do
    let(:contest) { build(:contest, starts_on: Date.new(2027, 3, 15)) }

    it "locks as New York opens on the first day, summer time there already" do
      expect(contest.locks_at).to eq(Time.utc(2027, 3, 15, 13, 30))
      expect(contest.locked?(Time.utc(2027, 3, 15, 13, 29, 59))).to be(false)
      expect(contest.locked?(Time.utc(2027, 3, 15, 13, 30))).to be(true)
    end

    it "locks at 14:30 UTC in winter" do
      expect(build(:contest, starts_on: Date.new(2027, 1, 4)).locks_at).to eq(Time.utc(2027, 1, 4, 14, 30))
    end
  end

  describe "validations" do
    before { travel_to(new_york("2027-01-02 12:00")) }

    it "starts on one of the sessions on offer" do
      expect(described_class.new(name: "Lunch", months: 3, starts_on: Date.new(2027, 1, 4))).to be_valid
      expect(described_class.new(name: "Lunch", months: 3, starts_on: Date.new(2027, 1, 3))).not_to be_valid
      expect(described_class.new(name: "Lunch", months: 3, starts_on: Date.new(2027, 3, 1))).not_to be_valid
    end

    it "sets its last day from its length" do
      contest = described_class.create!(name: "Lunch", months: 1, starts_on: Date.new(2027, 1, 4))
      expect(contest.ends_on).to eq(Date.new(2027, 2, 3))
    end

    it "takes a name as one line of plain text, without a link" do
      expect(described_class.new(name: " Sunday\nlunch\u202E ", months: 3, starts_on: Date.new(2027, 1, 4)).name)
        .to eq("Sunday lunch")
      %w[https://x.io www.spam.net spam.com].each do |name|
        expect(described_class.new(name: name, months: 3, starts_on: Date.new(2027, 1, 4))).not_to be_valid
      end
    end

    it "refuses a name longer than 40 characters" do
      expect(described_class.new(name: "a" * 41, months: 3, starts_on: Date.new(2027, 1, 4))).not_to be_valid
      expect(described_class.new(name: "a" * 40, months: 3, starts_on: Date.new(2027, 1, 4))).to be_valid
    end

    it "lasts a month, three months or a year" do
      expect(described_class.new(name: "Lunch", months: 6, starts_on: Date.new(2027, 1, 4))).not_to be_valid
    end
  end

  describe "tokens" do
    let(:contest) { create(:contest) }

    it "finds the contest by each of its links, and never by the other" do
      expect(described_class.from_join_token(contest.join_token)).to eq(contest)
      expect(described_class.from_organiser_token(contest.organiser_token)).to eq(contest)
      expect(described_class.from_join_token(contest.organiser_token)).to be_nil
      expect(described_class.from_organiser_token(contest.join_token)).to be_nil
      expect(described_class.from_join_token("made-up")).to be_nil
    end

    it "makes the organiser's link before a new one open nothing" do
      old = contest.organiser_token
      contest.new_organiser_link!
      expect(described_class.from_organiser_token(old)).to be_nil
      expect(described_class.from_organiser_token(contest.organiser_token)).to eq(contest)
      expect(described_class.from_join_token(contest.join_token)).to eq(contest)
    end

    it "dies with its contest" do
      token = contest.join_token
      contest.destroy!
      expect(described_class.from_join_token(token)).to be_nil
    end
  end
end
