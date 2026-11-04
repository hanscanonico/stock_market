# frozen_string_literal: true

module Funnel
  # Activation is defined in GLOSSARY.md. The lock makes "first" hold under concurrent requests.
  class ActivateService
    def self.call(...)
      new(...).call
    end

    def initialize(user:, via:)
      @user = user
      @via = via
    end

    def call
      return if @user.activated_at?

      @user.with_lock do
        next if @user.activated_at?

        # update_column: a milestone must not depend on the rest of the record being valid.
        @user.update_column(:activated_at, Time.current)
        TrackService.call(user: @user, event: :activated, properties: { via: @via })
      end
    rescue ActiveRecord::ActiveRecordError => e
      Sentry.capture_exception(e, extra: { user_id: @user.id, via: @via }) if Sentry.initialized?
    end
  end
end
