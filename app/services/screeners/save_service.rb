# frozen_string_literal: true

module Screeners
  # Returns the SavedScreener, saved or with what is wrong with it.
  class SaveService
    include Callable

    def initialize(user:, attributes:)
      @user = user
      @saved_screener = user.saved_screeners.build(attributes)
    end

    def call
      # Two requests at once must not both fit under the limit.
      Funnel::ActivateService.call(user: @user, via: "saved_screener") if @user.with_lock { @saved_screener.save }
      @saved_screener
    end
  end
end
