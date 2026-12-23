# frozen_string_literal: true

require "rails_helper"

RSpec.describe QuarterlyExpiries do
  def dates(year, juneteenth: true) = described_class.dates([year], juneteenth: juneteenth).map(&:iso8601)

  it "takes the third Friday of March, June, September and December", :aggregate_failures do
    expect(dates(2025)).to eq(%w[2025-03-21 2025-06-20 2025-09-19 2025-12-19])
    expect(described_class.dates(1990..2060, juneteenth: false)).to all(satisfy { |date| date.friday? || date.year == 2008 })
  end

  it "moves to Thursday if that is Good Friday, everywhere", :aggregate_failures do
    expect(dates(2008).first).to eq("2008-03-20")
    expect(dates(2008, juneteenth: false).first).to eq("2008-03-20")
  end

  it "moves to Thursday in New York alone if the exchange is closed for Juneteenth", :aggregate_failures do
    expect(dates(2026).second).to eq("2026-06-18")
    expect(dates(2027)).to eq(%w[2027-03-19 2027-06-17 2027-09-17 2027-12-17])
    expect(dates(2027, juneteenth: false).second).to eq("2027-06-18")
  end

  it "keeps Friday before New York closed for Juneteenth, and if June 19 is a Sunday", :aggregate_failures do
    expect(dates(2020).second).to eq("2020-06-19")
    expect(dates(2021).second).to eq("2021-06-18")
    expect(dates(2022).second).to eq("2022-06-17")
  end
end
