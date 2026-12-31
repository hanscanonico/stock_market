# frozen_string_literal: true

require "rails_helper"

RSpec.describe LetterTally do
  def count(event, count, day: Date.current) = described_class.upsert({ day: day, event: event, count: count }, unique_by: %i[day event])

  it "counts the confirmations and the letters against limits of their own", :aggregate_failures do
    2.times { described_class.record("written") }
    described_class.record("arrival")
    described_class.record("reminder")
    described_class.record("confirmed")

    expect(described_class.confirmations_left_today).to eq(described_class::CONFIRMATIONS_PER_DAY - 2)
    expect(described_class.letters_left_today).to eq(described_class::LETTERS_PER_DAY - 2)
    expect(described_class.find_by(event: "written").count).to eq(2)
  end

  it "keeps every letter's email while the forms of the day have used all the confirmations" do
    count("written", described_class::CONFIRMATIONS_PER_DAY + 10)

    expect(described_class.letters_left_today).to eq(described_class::LETTERS_PER_DAY)
  end

  it "keeps 25 emails a day in all, which leaves 30 for members beside the 45 of the emails at a cross" do
    total = described_class::CONFIRMATIONS_PER_DAY + described_class::LETTERS_PER_DAY

    expect([total, CrossEmailTally::CONFIRMATIONS_PER_DAY + CrossEmailTally::CROSSES_PER_DAY]).to eq([25, 45])
  end

  it "starts again the next day" do
    count("arrival", described_class::LETTERS_PER_DAY, day: Date.yesterday)

    expect(described_class.letters_left_today).to eq(described_class::LETTERS_PER_DAY)
  end

  it "never goes below none" do
    count("arrival", described_class::LETTERS_PER_DAY + 5)

    expect(described_class.letters_left_today).to eq(0)
  end

  it "refuses an event it doesn't know" do
    expect { described_class.record("opened") }.to raise_error(ArgumentError)
  end
end
