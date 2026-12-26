# frozen_string_literal: true

module Screeners
  # The scans a user has in a day, wherever they ask from. The same scan again is free.
  class Allowance
    def initialize(user)
      @user = user
    end

    def limit = Entitlement.daily_screener_scan_limit(@user)
    def remaining = limit && Entitlement.remaining(limit, used)
    def allows?(fingerprint) = counted?(fingerprint) || used < limit
    def counted?(fingerprint) = limit.nil? || ScreenerUsage.recorded?(@user, fingerprint)

    # Under a lock, or scans asked at once would all find the last one left. False if there was none.
    def spend(fingerprint)
      return true if counted?(fingerprint)

      @user.with_lock do
        next false unless used < limit

        ScreenerUsage.record!(@user, fingerprint)
        true
      end
    end

    private

    def used = ScreenerUsage.used_today(@user)
  end
end
