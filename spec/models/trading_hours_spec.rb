# frozen_string_literal: true

require "rails_helper"

RSpec.describe TradingHours do
  def seen_from(other_city, city, date) = described_class.seen_from(other_city, city, date).map { |time| time.strftime("%H:%M") }

  context "when only one city has changed its clocks" do
    it "finds the days" do
      expect(described_class.gaps(2027..2027)).to eq([Date.new(2027, 3, 14)..Date.new(2027, 3, 27), Date.new(2027, 10, 31)..Date.new(2027, 11, 6)])
    end
  end

  it "reads the hours of an exchange on the other city's clock", :aggregate_failures do
    expect(seen_from(:paris, :new_york, Date.new(2027, 3, 12))).to eq(%w[15:30 22:00])
    expect(seen_from(:paris, :new_york, Date.new(2027, 3, 15))).to eq(%w[14:30 21:00])
    expect(seen_from(:new_york, :paris, Date.new(2027, 11, 5))).to eq(%w[04:00 12:30])
    expect(seen_from(:new_york, :paris, Date.new(2027, 11, 8))).to eq(%w[03:00 11:30])
  end
end
