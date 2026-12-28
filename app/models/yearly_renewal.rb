# frozen_string_literal: true

YearlyRenewal = Data.define(:subscription_id, :user, :at, :cents, :currency)

# When the law wants a member told that their yearly plan will renew by itself: docs/adr/0044-renewal-notices.md.
class YearlyRenewal
  EARLIEST_NOTICE = 3.months
  LATEST_NOTICE = 1.month

  # Leaves a month of daily tries before LATEST_NOTICE, and two weeks to act once they are reported as failing.
  FIRST_TRY = 2.months
  OVERDUE = LATEST_NOTICE + 2.weeks

  def told? = user.present? && user.told_of_renewal?(at)

  def overdue? = !told? && at < OVERDUE.from_now
end
