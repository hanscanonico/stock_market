# frozen_string_literal: true

module ProTrialsHelper
  # A visitor creates an account first (WantedProTrial).
  def pro_trial_offered? = !user_signed_in? || current_user.pro_trial_available?

  # A screener's results have an address of their own, which the page around them doesn't show.
  def pro_trial_button(**)
    back_to = request.fullpath if request.get? || request.head?
    button_to t("pro_trials.offer"), pro_trial_path,
              params: { back_to: back_to }.compact, form: { data: { turbo_frame: "_top" } }, **
  end

  def pro_trial_ends_on(user = current_user)
    l(user.pro_trial_ends_at.to_date, format: :long) if user.pro_trial_running?
  end

  def free_plan_note = t(pro_trial_ends_on ? "pro_trials.plan_after" : "subscriptions.new.current_plan")
end
