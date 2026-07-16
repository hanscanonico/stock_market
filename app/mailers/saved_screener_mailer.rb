# frozen_string_literal: true

class SavedScreenerMailer < ApplicationMailer
  helper :indicator_alerts

  def new_matches(user, results)
    @user = user
    @results = results
    total = results.sum { |entry| entry[:matches].size }
    mail(to: user.email, subject: t("saved_screener_mailer.new_matches.subject", count: total))
  end
end
