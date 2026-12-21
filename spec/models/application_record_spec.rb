# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationRecord do
  describe ".fits_numeric_column?" do
    def fits?(value)
      IndicatorSnapshot.fits_numeric_column?(:value, value)
    end

    it "accepts a value just below the numeric(20,8) bound" do
      expect(fits?(BigDecimal("999999999999.99999999"))).to be(true)
      expect(fits?(-999_999_999_999.0)).to be(true)
    end

    it "rejects a value at or past the bound" do
      expect(fits?(1e12)).to be(false)
      expect(fits?(-4e13)).to be(false)
    end

    it "rejects NaN and Infinity" do
      expect(fits?(Float::NAN)).to be(false)
      expect(fits?(BigDecimal("NaN"))).to be(false)
      expect(fits?(-Float::INFINITY)).to be(false)
    end
  end
end
