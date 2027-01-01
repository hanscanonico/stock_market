# frozen_string_literal: true

module Funnel
  # The one way to record a funnel event; docs/adr/0008-funnel-events.md explains the consent gate.
  class TrackService
    EVENTS = %i[signed_up email_confirmed activated paywall_viewed checkout_started subscription_started
                backtest_completed backtest_limit_reached pro_trial_started contest_started contest_joined].freeze

    def self.call(...)
      new(...).call
    end

    # Without a +user+, the event counts a visitor who accepted analytics in this browser (+consented+), as nobody.
    def initialize(user:, event:, properties: {}, consented: false)
      raise ArgumentError, "unknown funnel event: #{event}" unless EVENTS.include?(event)

      @user = user
      @consented = consented
      @event = event
      @properties = properties
      @occurred_at = Time.current
    end

    def call
      return unless consented? && PosthogSettings.key

      ActiveRecord.after_all_transactions_commit { enqueue }
    end

    private

    # The uuid and timestamp are fixed here: retries must not duplicate the event, and a late job must not reorder it.
    def enqueue
      FunnelEventJob.perform_later(
        event: @event.to_s,
        distinct_id: @user ? @user.id.to_s : SecureRandom.uuid,
        properties: properties,
        timestamp: @occurred_at.iso8601(6),
        uuid: SecureRandom.uuid
      )
    rescue StandardError => e
      Sentry.capture_exception(e, extra: { event: @event, user_id: @user&.id }) if Sentry.initialized?
    end

    def consented? = @user ? @user.analytics_consented_at? : @consented

    # A visitor's event makes no person in PostHog, so each one stands alone.
    def properties
      return @properties.merge("$process_person_profile": false) unless @user

      @properties.merge(plan: @user.plan, role: @user.role, "$set": PosthogSettings.person_properties(@user))
    end
  end
end
