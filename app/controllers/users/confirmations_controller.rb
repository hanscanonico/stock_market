# frozen_string_literal: true

module Users
  class ConfirmationsController < Devise::ConfirmationsController
    def show
      super do |user|
        next unless first_confirmation?(user)

        record_analytics_consent(user)
        Funnel::TrackService.call(user:, event: :email_confirmed)
      end
    end

    private

    # Confirming a changed address also saves confirmed_at, but only that path changes the email.
    def first_confirmation?(user)
      user.saved_change_to_confirmed_at? && !user.saved_change_to_email?
    end
  end
end
