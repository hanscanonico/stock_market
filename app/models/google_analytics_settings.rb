# frozen_string_literal: true

module GoogleAnalyticsSettings
  # Elsewhere, our own test runs would count as visits.
  def self.measurement_id = ("G-RWDGZT13EL" if Rails.env.production?)
end
