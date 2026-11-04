# frozen_string_literal: true

module Users
  class RegistrationsController < Devise::RegistrationsController
    def create
      super do |user|
        next unless user.persisted?

        record_analytics_consent(user)
        Funnel::TrackService.call(user:, event: :signed_up)
      end
    end
  end
end
