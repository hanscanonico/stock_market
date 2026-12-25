# frozen_string_literal: true

class SignupBotTrap
  HONEYPOT_PARAM = :website
  STAMP_PARAM = :form_stamp

  def self.stamp(now: Time.current)
    verifier.generate(now.to_f, purpose: :signup_form, expires_in: 1.month)
  end

  def self.tripped?(params, now: Time.current)
    return true if params[HONEYPOT_PARAM].present?

    rendered_at = verifier.verified(params[STAMP_PARAM].to_s, purpose: :signup_form)
    rendered_at.nil? || now.to_f - rendered_at < Rails.configuration.x.signup_minimum_fill_seconds
  end

  def self.verifier
    Rails.application.message_verifier(:signup_bot_trap)
  end
end
