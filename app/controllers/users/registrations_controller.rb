# frozen_string_literal: true

module Users
  class RegistrationsController < Devise::RegistrationsController
    include Devise::Controllers::Rememberable

    before_action :drop_bot_signup, only: :create
    helper_method :signup_form_stamp

    def create
      super do |user|
        next unless user.persisted?

        record_analytics_consent(user)
        forget_signup_source
        forget_wanted_pro_trial
        Funnel::TrackService.call(user:, event: :signed_up)
      end
    end

    # A new password voids the cookies that keep its owner signed in. This browser gets another if it had one.
    def update
      remembered = remember_me_is_active?(current_user)
      super { |user| remember_me(user) if remembered && user.errors.empty? }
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
      resource.assign_attributes(locale: I18n.locale, pro_trial_wanted: pro_trial_wanted?,
                                 **signup_source.user_attributes)
    end

    # The messages say where the link was sent, so that a mistyped address shows.
    def devise_i18n_options(options)
      return options if resource.nil?

      { email: resource.unconfirmed_email || resource.email, **options }
    end

    def signup_form_stamp = SignupBotTrap.stamp

    # Same answer as a real signup, so a bot learns nothing it could adapt to.
    def drop_bot_signup
      return unless SignupBotTrap.tripped?(params)

      Rails.logger.info("Dropped bot signup from #{request.remote_ip}")
      build_resource(sign_up_params.slice(:email))
      resource.validate
      set_flash_message!(:notice, :signed_up_but_unconfirmed)
      redirect_to after_inactive_sign_up_path_for(resource), status: :see_other
    end
  end
end
