# frozen_string_literal: true

module Screeners
  # The scans a user has in a day, wherever they ask from. The same scan again is free.
  class Allowance
    def initialize(user)
      @user = user
    end

    def limit = Entitlement.daily_screener_scan_limit(@user)
    def remaining = Entitlement.remaining(limit, used)

    # A scan of today that already counts, or of a member who has no limit.
    def counted?(fingerprint) = limit.nil? || ScreenerUsage.recorded?(@user, fingerprint)

    # Under a lock, or scans asked at once would all find the last one left. False if there was none.
    def spend(fingerprint)
      return true if counted?(fingerprint)

      @user.with_lock do
        next false unless Entitlement.within_limit?(limit, used)

        ScreenerUsage.record!(@user, fingerprint)
        true
      end
    end

    private

    def used = @user ? ScreenerUsage.used_today(@user) : 0
  end
end
