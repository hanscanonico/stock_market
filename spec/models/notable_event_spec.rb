# frozen_string_literal: true

require "rails_helper"

RSpec.describe NotableEvent do
  let(:day) { Date.new(2027, 3, 10) }

  def note(occurred_on: day, **attributes)
    described_class.note(kind: "cross", subject: "^GSPC", variant: "death", occurred_on: occurred_on, **attributes)
  end

  describe ".note" do
    it "keeps an event once, with its facts", :aggregate_failures do
      event = note(facts: { previous_on: "2025-04-14" })

      expect(event).to have_attributes(occurred_on: day, facts: { "previous_on" => "2025-04-14" }, emailed_on: nil)
      expect(note).to be_nil
      expect(described_class.count).to eq(1)
    end

    it "takes an event that a corrected price moved by up to 10 days for the one already kept", :aggregate_failures do
      note

      expect([note(occurred_on: day + 10), note(occurred_on: day - 10)]).to eq([nil, nil])
      expect(note(occurred_on: day + 11)).to be_present
    end

    it "keeps each worst day of a crash, but a worst day once", :aggregate_failures do
      worst = { kind: "extreme_day", variant: "worst" }

      expect([note(**worst), note(**worst, occurred_on: day + 1)]).to all(be_present)
      expect(note(**worst, facts: { change: -6.1 })).to be_nil
    end

    it "keeps the events of another kind, index or direction on the same day" do
      note
      others = [note(variant: "golden"), note(subject: "^FCHI"), note(kind: "record", variant: "death")]

      expect(others).to all(be_present)
    end
  end

  it "puts the rarest kinds first" do
    %w[period_end cross bear_market].each { |kind| note(kind: kind) }

    expect(described_class.rarest_first.pluck(:kind)).to eq(%w[bear_market cross period_end])
  end
end
