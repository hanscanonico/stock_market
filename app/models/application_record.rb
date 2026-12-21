# frozen_string_literal: true

class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # A numeric(p, s) column holds magnitudes below 10**(p - s); Postgres raises past that and on
  # Infinity. It would store NaN, but NaN is no reading.
  def self.fits_numeric_column?(attribute, value)
    type = type_for_attribute(attribute)
    value.abs < 10**(type.precision - type.scale)
  end
end
