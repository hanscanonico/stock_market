# frozen_string_literal: true

module Maintenance
  class RetentionJob < ApplicationJob
    queue_as :maintenance

    # Small batches keep each DELETE's locks short on the 1GB host.
    BATCH_SIZE = 1_000

    Policy = Data.define(:period, :expired)

    POLICIES = {
      # Ages by created_at (when we resolved it), not event_created_at; see docs/adr/0004-stripe-webhook-ordering.md.
      "stripe_events" => Policy.new(period: 90.days, expired: ->(cutoff) { StripeEvent.where(created_at: ...cutoff) })
    }.freeze

    def perform
      deleted = POLICIES.transform_values { |policy| prune(policy) }
      Rails.logger.info("Retention sweep deleted #{deleted.map { |table, count| "#{table}=#{count}" }.join(' ')}")
    end

    private

    def prune(policy)
      policy.expired.call(policy.period.ago).in_batches(of: BATCH_SIZE).delete_all
    end
  end
end
