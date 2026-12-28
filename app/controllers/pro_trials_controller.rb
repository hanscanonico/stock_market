# frozen_string_literal: true

class ProTrialsController < ApplicationController
  before_action :ask_to_sign_up, unless: :user_signed_in?

  def create
    message = start_pro_trial(current_user)
    back_to = url_from(params[:back_to])
    back_to ? redirect_to(back_to, **message) : redirect_back_or_to(root_path, **message)
  end

  private

  def ask_to_sign_up
    want_pro_trial
    store_location_for(:user, new_subscription_path)
    redirect_to new_user_registration_path, notice: t("gates.pro_trial_signup")
  end
end
