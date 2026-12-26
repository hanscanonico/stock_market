# frozen_string_literal: true

module Funnel
  # The one way to record a funnel event; docs/adr/0008-funnel-events.md explains the consent gate.
  class TrackService
    EVENTS = %i[signed_up email_confirmed activated paywall_viewed checkout_started subscription_started
                backtest_completed backtest_limit_reached].freeze

    def self.call(...)
      new(...).call
    end

    def initialize(user:, event:, properties: {})
      raise ArgumentError, "unknown funnel event: #{event}" unless EVENTS.include?(event)

      @user = user
      @event = event
      @properties = properties
      @occurred_at = Time.current
    end

    def call
      return unless @user.analytics_consented_at? && PosthogSettings.key

      ActiveRecord.after_all_transactions_commit { enqueue }
    end

    private

    # The uuid and timestamp are fixed here: retries must not duplicate the event, and a late job must not reorder it.
    def enqueue
      FunnelEventJob.perform_later(
        event: @event.to_s,
        distinct_id: @user.id.to_s,
        properties: @properties.merge(plan: @user.plan, role: @user.role, **person_set),
        timestamp: @occurred_at.iso8601(6),
        uuid: SecureRandom.uuid
      )
    rescue StandardError => e
      Sentry.capture_exception(e, extra: { event: @event, user_id: @user.id }) if Sentry.initialized?
    end

    def person_set
      properties = PosthogSettings.person_properties(@user)
      properties.empty? ? {} : { "$set": properties }
    end
  end
end
