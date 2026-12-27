# frozen_string_literal: true

class ProTrialsController < ApplicationController
  before_action :authenticate_user!

  def create
    message = if Users::StartProTrialService.call(current_user)
                { notice: t(".started", date: helpers.pro_trial_ends_on) }
              else
                { alert: t(".unavailable") }
              end
    redirect_back_or_to root_path, **message
  end
end
