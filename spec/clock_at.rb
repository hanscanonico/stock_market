# frozen_string_literal: true

# Moves the clock of a run to a coming date, in UTC: CLOCK_AT=2027-01-01 bundle exec rspec -r ./spec/clock_at.rb
# It keeps ticking and travel_to still works, but the database keeps its own clock.
require "date"

CLOCK_SHIFT = DateTime.iso8601(ENV.fetch("CLOCK_AT")).to_time.to_f - Time.now.to_f

class << Time
  alias unshifted_now now
  def now(**) = unshifted_now(**) + CLOCK_SHIFT
end

class << Date
  def today(...) = Time.now.getlocal.to_date
end

class << DateTime
  def now(...) = Time.now.getlocal.to_datetime
end
