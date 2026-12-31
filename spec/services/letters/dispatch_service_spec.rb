# frozen_string_literal: true

require "rails_helper"

RSpec.describe Letters::DispatchService do
  include ActiveJob::TestHelper

  let(:dates) { seed_sp500(Date.new(2026, 3, 2), 100, 95, 89, 92) }

  def queued(kind)
    enqueued_jobs.select { |job| job["arguments"].last == kind }.map { |job| job["arguments"].first }
  end

  it "queues the letters written before the fall's first close past the line", :aggregate_failures do
    due = create(:letter, :confirmed, after_date: dates[1])
    create(:letter, :confirmed, after_date: dates[2])
    create(:letter, :confirmed, fall: 20, after_date: dates[0])
    create(:letter, after_date: dates[0])

    described_class.call

    expect(queued("arrival")).to eq([due.id])
    expect(queued("reminder")).to be_empty
  end

  it "queues the oldest confirmations first, within the emails left for the day" do
    _newer, older = [1.day.ago, 3.days.ago].map { |at| create(:letter, :confirmed, confirmed_at: at, after_date: dates[0]) }
    LetterTally.upsert({ day: Date.current, event: "reminder", count: LetterTally::LETTERS_PER_DAY - 1 }, unique_by: %i[day event])

    described_class.call

    expect(queued("arrival")).to eq([older.id])
  end

  it "leaves the reminders for the next day once the letters use the emails left" do
    leaving = create(:letter, :confirmed, confirmed_at: 2.years.ago, after_date: dates[0])
    create(:letter, :confirmed, fall: 20, confirmed_at: 2.years.ago)
    LetterTally.upsert({ day: Date.current, event: "reminder", count: LetterTally::LETTERS_PER_DAY - 1 }, unique_by: %i[day event])

    described_class.call

    expect([queued("arrival"), queued("reminder")]).to eq([[leaving.id], []])
  end

  it "queues the yearly reminders after the letters, but not for a letter that leaves" do
    dates
    leaving = create(:letter, :confirmed, confirmed_at: 2.years.ago, after_date: dates[0])
    waiting = create(:letter, :confirmed, fall: 20, confirmed_at: 2.years.ago)

    described_class.call

    expect([queued("arrival"), queued("reminder")]).to eq([[leaving.id], [waiting.id]])
  end
end
