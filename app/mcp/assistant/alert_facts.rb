# frozen_string_literal: true

module Assistant
  module AlertFacts
    def self.of(alert)
      { **AssetFacts.identity(alert.asset),
        goes_off_if: "#{alert.rise? ? 'rises' : 'falls'} to #{AssetFacts.figure(alert.price)}" }
    end
  end
end
