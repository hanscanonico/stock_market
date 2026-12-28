# frozen_string_literal: true

module Users
  class PasswordsController < Devise::PasswordsController
    # The account page sends a link to people who sign in with Google, and they open it while signed in.
    skip_before_action :require_no_authentication
    skip_before_action :assert_reset_token_passed
    helper_method :other_account

    # Tried without a password, the link says whose account it is for, or that it no longer works.
    def edit
      self.resource = resource_class.reset_password_by_token(reset_password_token: params[:reset_password_token])
      return offer_another_link if dead_link?

      resource.errors.clear
      set_minimum_password_length
    end

    def update
      super do |user|
        return offer_another_link if dead_link?
        next if user.errors.any?

        user.update!(google_uid: nil) if user.google_connected?
        sign_out(resource_name)
        user.remember_me = true
      end
    end

    private

    def dead_link? = resource.errors.include?(:reset_password_token)

    def offer_another_link = render(:new, formats: :html, status: :unprocessable_content)

    def other_account = (current_user unless current_user == resource)

    def after_sending_reset_password_instructions_path_for(_resource_name)
      user_signed_in? ? edit_user_registration_path : super
    end
  end
end
