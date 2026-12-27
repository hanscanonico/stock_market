# frozen_string_literal: true

class SavedScreenerMailer < ApplicationMailer
  helper :application, :indicator_alerts, :screeners

  def new_matches(user, results)
    @user = user
    @results = results
    total = results.sum { |entry| entry[:matches].size }
    recurring_mail("saved_screeners", user, subject: t("saved_screener_mailer.new_matches.subject", count: total))
  end
end
