# frozen_string_literal: true

class ProTrialsController < ApplicationController
  before_action :authenticate_user!

  def create
    Users::StartProTrialService.call(current_user)
    ends_on = helpers.pro_trial_ends_on
    message = ends_on ? { notice: t(".started", date: ends_on) } : { alert: t(".unavailable") }
    back_to = url_from(params[:back_to])
    back_to ? redirect_to(back_to, **message) : redirect_back_or_to(root_path, **message)
  end
end
