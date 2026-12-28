# frozen_string_literal: true

module Billing
  # The yearly plans that Stripe will renew by the given time, with their members: nil for one that no account holds.
  class YearlyRenewalsService
    def self.call(before:)
      new(before).call
    end

    def initialize(before)
      @before = before
    end

    def call
      members = User.where(stripe_subscription_id: subscriptions.map(&:id)).index_by(&:stripe_subscription_id)
      subscriptions.map { |subscription| renewal(subscription, members[subscription.id]) }
    end

    private

    def subscriptions
      @subscriptions ||= Stripe::Subscription.list(status: "active", current_period_end: period, limit: 100)
                                             .auto_paging_each.select { yearly?(it) && it.cancel_at.nil? }
    end

    def period = { gt: Time.current.to_i, lte: @before.to_i }

    def yearly?(subscription) = plan(subscription).price.recurring.interval == "year"

    def plan(subscription) = subscription.items.data.first

    def renewal(subscription, user)
      item = plan(subscription)
      YearlyRenewal.new(subscription_id: subscription.id, user: user, at: Time.zone.at(item.current_period_end),
                        cents: item.price.unit_amount, currency: item.price.currency.upcase)
    end
  end
end
