# frozen_string_literal: true

require "rails_helper"

RSpec.describe BondHolidays do
  def closed(*dates) = dates.select { |date| described_class.include?(Date.iso8601(date)) }

  it "closes on Columbus Day, the second Monday of October" do
    expect(closed("2023-10-09", "2024-10-14", "2024-10-07", "2024-10-15", "2025-10-13", "2024-09-09")).to eq(%w[2023-10-09 2024-10-14 2025-10-13])
  end

  it "closes on Veterans Day, or the Monday after a Sunday" do
    expect(closed("2024-11-11", "2018-11-12", "2024-11-12", "2023-11-10", "2025-11-11", "2025-12-11")).to eq(%w[2024-11-11 2018-11-12 2025-11-11])
  end

  it "leaves alone the years in which they fell on other dates" do
    expect(closed("1967-10-09", "1975-11-11", "1978-10-09")).to eq(%w[1978-10-09])
  end
end
