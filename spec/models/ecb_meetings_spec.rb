# frozen_string_literal: true

require "rails_helper"

RSpec.describe EcbMeetings do
  let(:known) { described_class::ALL.select { |decision| decision.date.year < 2027 } }

  it "holds eight decisions a year in order, on a Wednesday or a Thursday", :aggregate_failures do
    dates = described_class::ALL.map(&:date)

    expect(dates).to eq(dates.uniq.sort)
    expect(dates.map(&:wday).uniq).to contain_exactly(3, 4)
    expect(dates.group_by(&:year).transform_values(&:size).values.uniq).to eq([8])
  end

  it "starts from a hold in January 2015" do
    expect(described_class::ALL.first).to have_attributes(date: Date.new(2015, 1, 22), rate: -0.2, kind: :held)
  end

  it "knows the dates of 2027" do
    coming = described_class::ALL.select { |decision| decision.date.year == 2027 }

    expect(coming.map { |decision| decision.date.iso8601 }).to eq(%w[2027-02-04 2027-03-18 2027-04-29 2027-06-10 2027-07-22 2027-09-09 2027-10-28 2027-12-16])
  end

  it "dates each hike and each cut", :aggregate_failures do
    dates = known.group_by(&:kind).transform_values { |decisions| decisions.map { |decision| decision.date.iso8601 } }

    expect(dates[:cut]).to eq(%w[2015-12-03 2016-03-10 2019-09-12 2024-06-06 2024-09-12 2024-10-17 2024-12-12 2025-01-30 2025-03-06 2025-04-17 2025-06-05])
    expect(dates[:raised]).to eq(%w[2022-07-21 2022-09-08 2022-10-27 2022-12-15 2023-02-02 2023-03-16 2023-05-04 2023-06-15 2023-07-27 2023-09-14
                                    2026-06-11 2026-09-10 2026-12-17])
  end
end
