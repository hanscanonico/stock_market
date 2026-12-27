# frozen_string_literal: true

class ProTrialsController < ApplicationController
  before_action :authenticate_user!

  def create
    ends_at = Users::StartProTrialService.call(current_user)
    message = if ends_at
                { notice: t(".started", date: l(ends_at.to_date, format: :long)) }
              else
                { alert: t(".unavailable") }
              end
    redirect_to url_from(params[:return_to]) || url_from(request.referer) || root_path, **message
  end
end
