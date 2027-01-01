# frozen_string_literal: true

require "rails_helper"

RSpec.describe Sp500 do
  include ActiveSupport::Testing::TimeHelpers

  # A company's second share class, each a line of its own in the index.
  let(:second_classes) { %w[GOOG FOX NWS DISCK UA CMCSK TFCF] }
  let(:days) { described_class::CHANGES.map(&:date).flat_map { [it - 1, it] }.uniq.select { it >= described_class::KNOWN_FROM } }

  it "holds about 500 companies on every day, from the file's members and its changes", :aggregate_failures do
    days.each do |day|
      members = described_class.members_on(day)

      expect((members - second_classes).size).to be_between(498, 502), "#{day}: #{members.size}"
      expect(members.size).to be <= 507, day.to_s
    end
  end

  context "with every change made in order" do
    it "has a company join only while out and leave only while in" do
      held = described_class.members_on(described_class::KNOWN_FROM).to_set
      wrong = described_class::CHANGES.reverse.each_with_object([]) do |change, found|
        found << [change.date, change.joined] if change.joined && held.include?(change.joined)
        found << [change.date, change.left] if change.left && held.exclude?(change.left)
        held.delete(change.left)
        held << change.joined if change.joined
      end

      expect(wrong).to be_empty
    end
  end

  it "gives every change a date since 2008, a reason and a source", :aggregate_failures do
    described_class::CHANGES.each do |change|
      expect(change.date).to be >= described_class::KNOWN_FROM
      expect(change.why).to be_in(described_class::REASONS), change.inspect
      expect([nil, *described_class::REASONS]).to include(change.added_as)
      expect(change.source).to start_with("http")
      expect(change.announced).to be_nil.or(be_between(change.date - 90, change.date)), change.inspect
    end
  end

  it "prices each company or names it, never both" do
    symbols = [*described_class::MEMBERS, *described_class::CHANGES.flat_map { [it.joined, it.left] }].compact.uniq
    defined = Asset.all_defined_symbols.pluck(:symbol)

    expect(symbols.reject { defined.include?(it) || described_class::NAMES.key?(it) }).to be_empty
    expect(described_class::NAMES.keys & defined).to be_empty
  end

  it "follows a company under its ticker of today, and keeps a reused ticker's old holder apart", :aggregate_failures do
    echo = described_class::CHANGES.find { it.joined == "ECHO" }

    expect([echo.date, echo.joined_then]).to eq([Date.new(2026, 3, 23), "SATS"])
    expect(described_class.members_on(Date.new(2008, 6, 1))).to include("WM.2008", "WM", "BUD.2008")
    expect(described_class.members_on(Date.new(2008, 6, 1))).not_to include("BUD")
  end

  it "rebuilds each year's end", :aggregate_failures do
    expect(described_class.members_at_end_of(2026).size).to eq(503)
    expect(described_class.members_at_end_of(2025)).to include("ARE", "MOS", "KVUE")
    expect(described_class.members_at_end_of(2025)).not_to include("LNG", "ROIV", "HONA")
    expect(described_class.members_at_end_of(2025).size).to eq(503)
  end

  it "knows nothing before 2008" do
    expect { described_class.members_on(Date.new(2007, 12, 31)) }.to raise_error(ArgumentError)
  end

  context "with a change announced and still to come" do
    before do
      stub_sp500(members: %w[A B], changes: [{ date: Date.new(2027, 1, 4), announced: Date.new(2026, 12, 28),
                                               joined: "C", left: "B", why: "size", source: "https://example.com" }])
      stub_const("Sp500::MEMBERS_ON", Date.new(2026, 12, 31))
    end

    it "lists it until its day, then counts it among the members", :aggregate_failures do
      travel_to(Date.new(2027, 1, 3))
      expect([described_class.members_on(Date.current), described_class.coming.map(&:joined)]).to eq([%w[A B], ["C"]])

      travel_to(Date.new(2027, 1, 4))
      expect([described_class.members_on(Date.current), described_class.coming]).to eq([%w[A C], []])
    end
  end

  context "with changes since the file's members" do
    before do
      stub_sp500(members: %w[A C], changes: [{ date: Date.new(2026, 6, 1), joined: "C", left: "B", why: "size",
                                               source: "https://example.com" }])
    end

    it "gives each company's spells as a member" do
      expect(described_class.spans.map(&:deconstruct))
        .to contain_exactly(["B", described_class::KNOWN_FROM, Date.new(2026, 6, 1)], ["A", described_class::KNOWN_FROM, nil],
                            ["C", Date.new(2026, 6, 1), nil])
    end
  end

  context "with changes on both sides of the file's members" do
    before do
      stub_sp500(members: %w[A C E], members_on: Date.new(2026, 12, 31), changes: [
        { date: Date.new(2026, 6, 1), joined: "C", left: "B", why: "size", source: "https://example.com/c" },
        { date: Date.new(2026, 12, 31), joined: "E", left: "F", why: "size", source: "https://example.com/e" },
        { date: Date.new(2027, 3, 1), joined: "D", left: "A", why: "size", source: "https://example.com/d" }
      ])
    end

    it "counts a company in from its first day, and out from the day it leaves", :aggregate_failures do
      expect(described_class.members_on(Date.new(2026, 5, 29))).to eq(%w[A B F])
      expect(described_class.members_on(Date.new(2026, 6, 1))).to eq(%w[A C F])
      expect(described_class.members_on(Date.new(2026, 12, 30))).to eq(%w[A C F])
      expect(described_class.members_on(Date.new(2026, 12, 31))).to eq(%w[A C E])
      expect(described_class.members_on(Date.new(2027, 2, 26))).to eq(%w[A C E])
      expect(described_class.members_on(Date.new(2027, 3, 1))).to eq(%w[C D E])
    end

    it "counts a company among the additions from its first day" do
      expect(described_class.additions(Date.new(2026, 6, 1)).map(&:joined)).to eq(["C"])
    end
  end
end
