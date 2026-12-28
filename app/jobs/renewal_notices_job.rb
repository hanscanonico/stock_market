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

  # The next invoice, as the price alone leaves out a coupon.
  def tell(renewal)
    invoice = Stripe::Invoice.create_preview(subscription: renewal.subscription_id)
    PlanMailer.renewal_notice(renewal.user, renewal.at, invoice.total, invoice.currency.upcase).deliver_later
  rescue StandardError => e
    Rails.logger.error("RenewalNoticesJob: user #{renewal.user.id} failed: #{e.message}")
    Sentry.capture_exception(e, extra: { user_id: renewal.user.id }) if Sentry.initialized?
  end

  def report(overdue)
    return if overdue.empty?

    alert("yearly plans about to renew without their notice", extra: { subscriptions: overdue.map(&:subscription_id) })
  end
end
