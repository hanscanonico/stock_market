# frozen_string_literal: true

# Each day until the email has left: PlanMailer marks the member as told once it has.
class RenewalNoticesJob < ApplicationJob
  include HealthAlerting

  queue_as :notifications

  retry_on(*UseNewCardJob::PASSING_ERRORS, wait: :polynomially_longer, attempts: 8)

  def perform
    renewals = Billing::YearlyRenewalsService.call(before: YearlyRenewal::FIRST_TRY.from_now).reject(&:told?)
    renewals.select(&:user).each { |renewal| tell(renewal) }
    report(renewals.select(&:overdue?))
  end

  private

  def tell(renewal)
    PlanMailer.renewal_notice(renewal.user, renewal.at, renewal.cents, renewal.currency).deliver_later
  end

  def report(overdue)
    return if overdue.empty?

    alert("yearly plans about to renew without their notice", extra: { subscriptions: overdue.map(&:subscription_id) })
  end
end
