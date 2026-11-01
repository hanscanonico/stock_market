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
      @user.with_lock do
        next if @user.activated_at?

        @user.update_column(:activated_at, Time.current)
        TrackService.call(user: @user, event: :activated, properties: { via: @via })
      end
    end
  end
end
