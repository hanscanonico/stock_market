# frozen_string_literal: true

module Jobs
  # While the queue database is down, Solid Queue's supervisor fails once per restarted process, about four times a
  # second, so each kind of error is sent once per quiet period.
  class ThreadErrorReportService
    QUIET_PERIOD = 10.minutes
    REPORTED_AT = Concurrent::Map.new

    def self.call(error)
      new(error).call
    end

    def initialize(error)
      @error = error
    end

    def call
      return if Sentry.exception_captured?(@error) || !first_in_quiet_period?

      Sentry.capture_exception(@error)
    end

    private

    def first_in_quiet_period?
      now = Time.current
      first = false
      REPORTED_AT.compute(@error.class.name) do |reported_at|
        first = reported_at.nil? || reported_at <= now - QUIET_PERIOD
        first ? now : reported_at
      end
      first
    end
  end
end
