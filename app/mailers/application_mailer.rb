# frozen_string_literal: true

class ApplicationMailer < ActionMailer::Base
  default from: "VantageLedger <noreply@vantage-ledger.com>"
  layout "mailer"

  # Every email takes the user it goes to first, and is written in the language of their account.
  def process(_email, user, *, **)
    I18n.with_locale(user.locale) { super }
  end

  def default_url_options
    super.merge(LocalizedPath.url_options)
  end
end
