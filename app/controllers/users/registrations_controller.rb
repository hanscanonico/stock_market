# frozen_string_literal: true

module Users
  class RegistrationsController < Devise::RegistrationsController
    before_action :drop_bot_signup, only: :create
    helper_method :signup_form_stamp

    def create
      super do |user|
        next unless user.persisted?

        record_analytics_consent(user)
        forget_signup_source
        Funnel::TrackService.call(user:, event: :signed_up)
      end
    end

    # Stripe would go on charging for an account that no longer exists.
    def destroy
      return super unless resource.may_be_charged?

      alert = t("devise.registrations.edit.cancel_subscription_first")
      redirect_to edit_user_registration_path, alert:, status: :see_other
    end

    private

    def build_resource(hash = {})
      super
      resource.assign_attributes(locale: I18n.locale, **signup_source.user_attributes)
    end

    def signup_form_stamp = SignupBotTrap.stamp

    # Same answer as a real signup, so a bot learns nothing it could adapt to.
    def drop_bot_signup
      return unless SignupBotTrap.tripped?(params)

      Rails.logger.info("Dropped bot signup from #{request.remote_ip}")
      redirect_to root_path, notice: t("devise.registrations.signed_up_but_unconfirmed")
    end
  end
end
