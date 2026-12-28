# frozen_string_literal: true

# A visitor who asks for the free trial of Pro gets it as they sign in. Until then the session keeps the wish, or the
# account they create (users.pro_trial_wanted): the link that confirms it may open in another browser.
module WantedProTrial
  SESSION_KEY = :pro_trial_wanted_until
  # Later, they may be back for something else.
  WANTED_FOR = 1.hour

  private

  def want_pro_trial
    session[SESSION_KEY] = WANTED_FOR.from_now.to_i
  end

  def pro_trial_wanted? = session[SESSION_KEY].to_i > Time.current.to_i
  def forget_wanted_pro_trial = session.delete(SESSION_KEY)

  def after_sign_in_path_for(user)
    flash.update(start_pro_trial(user)) if user.pro_trial_due? || pro_trial_wanted?
    forget_wanted_pro_trial
    super
  end

  # Returns the message to show, true as well of a trial that was already running.
  def start_pro_trial(user)
    Users::StartProTrialService.call(user)
    ends_on = helpers.pro_trial_ends_on(user)
    ends_on ? { notice: t("pro_trials.create.running", date: ends_on) } : { alert: t("pro_trials.create.unavailable") }
  end
end
