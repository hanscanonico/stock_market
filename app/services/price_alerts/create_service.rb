# frozen_string_literal: true

module PriceAlerts
  # Returns the alert, saved or with what is wrong with it.
  class CreateService
    include Callable

    # +live+ is the asset's newest price, a LiveQuotes::InstrumentPrice.
    def initialize(user:, attributes:, live: nil)
      @user = user
      @alert = user.price_alerts.build(attributes)
      @live = live
    end

    def call
      @alert.arm(@live || newest_price)
      Funnel::ActivateService.call(user: @user, via: "price_alert") if save
      @alert
    end

    private

    # Two requests at once must not both fit under the free plan's limit.
    def save = @user.with_lock { @alert.save }

    def newest_price = (LiveQuotes::InstrumentPrice.build(asset: @alert.asset) if @alert.asset)
  end
end
