# frozen_string_literal: true

require "rails_helper"

RSpec.describe LetterTally do
  it "counts what each day sent, against the limit", :aggregate_failures do
    2.times { described_class.record("written") }
    described_class.record("arrival")
    described_class.record("confirmed")

    expect(described_class.mail_left_today).to eq(described_class::MAIL_PER_DAY - 3)
    expect(described_class.find_by(event: "written").count).to eq(2)
  end

  it "starts again the next day" do
    described_class.upsert({ day: Date.yesterday, event: "arrival", count: described_class::MAIL_PER_DAY },
                           unique_by: %i[day event])

    expect(described_class.mail_left_today).to eq(described_class::MAIL_PER_DAY)
  end

  it "never goes below none" do
    described_class.upsert({ day: Date.current, event: "arrival", count: described_class::MAIL_PER_DAY + 5 },
                           unique_by: %i[day event])

    expect(described_class.mail_left_today).to eq(0)
  end

  it "refuses an event it doesn't know" do
    expect { described_class.record("opened") }.to raise_error(ArgumentError)
  end
end
