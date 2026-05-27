# frozen_string_literal: true

require "rails_helper"

RSpec.describe RomanNumeral do
  describe ".from_integer" do
    {
      1 => "I",
      2 => "II",
      3 => "III",
      4 => "IV",
      9 => "IX",
      40 => "XL",
      90 => "XC",
      142 => "CXLII",
      400 => "CD",
      999 => "CMXCIX",
      1000 => "M",
      1994 => "MCMXCIV",
      2026 => "MMXXVI"
    }.each do |input, expected|
      it "converts #{input} to #{expected}" do
        expect(described_class.from_integer(input)).to eq(expected)
      end
    end

    it "raises for zero" do
      expect { described_class.from_integer(0) }.to raise_error(ArgumentError)
    end

    it "raises for negative integers" do
      expect { described_class.from_integer(-5) }.to raise_error(ArgumentError)
    end
  end
end
