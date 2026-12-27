# frozen_string_literal: true

module IndicatorAlerts
  # Returns the alert, saved or with what is wrong with it.
  class CreateService
    include Callable

    def initialize(user:, attributes:)
      @user = user
      @alert = user.indicator_alerts.build(attributes)
    end

    def call
      # Two requests at once must not both fit under the free plan's limit.
      Funnel::ActivateService.call(user: @user, via: "indicator_alert") if @user.with_lock { @alert.save }
      @alert
    end
  end
end
