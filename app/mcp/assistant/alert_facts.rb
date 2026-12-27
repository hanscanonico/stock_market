# frozen_string_literal: true

module Assistant
  module AlertFacts
    def self.of(alert)
      { **AssetFacts.identity(alert.asset),
        goes_off_if: "#{alert.rise? ? 'rises' : 'falls'} to #{AssetFacts.figure(alert.price)}" }
    end

    # Nil if its user paused it.
    def self.why_paused(alert) = ("the free plan keeps #{alert.plan_keeps} on" if alert.plan_keeps)
  end
end
