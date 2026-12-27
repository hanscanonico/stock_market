# frozen_string_literal: true

module ProTrialsHelper
  def pro_trial_offered? = user_signed_in? && current_user.pro_trial_available?

  def pro_trial_button(**)
    button_to t("pro_trials.offer"), pro_trial_path, params: { return_to: pro_trial_return_path }.compact,
                                                     form: { data: { turbo_frame: "_top" } }, **
  end

  def pro_trial_ends_on
    l(current_user.pro_trial_ends_at.to_date, format: :long) if user_signed_in? && current_user.pro_trial_running?
  end

  private

  # A page reached by a form, such as one shown again with its errors, has no address to come back to.
  def pro_trial_return_path = (request.fullpath if request.get?)
end
