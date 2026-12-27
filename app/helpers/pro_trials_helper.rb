# frozen_string_literal: true

module ProTrialsHelper
  def pro_trial_offered? = user_signed_in? && current_user.pro_trial_available?

  # A page reached by a form, such as one shown again with its errors, has no address to come back to.
  def pro_trial_return_path = (request.fullpath if request.get?)

  def pro_trial_ends_on
    current_user.pro_trial_ends_at.to_date if user_signed_in? && current_user.pro_trial_running?
  end
end
