# frozen_string_literal: true

class ApplicationMailer < ActionMailer::Base
  default from: "VantageLedger <noreply@vantage-ledger.com>"
  layout "mailer"

  def default_url_options
    super.merge(LocalizedPath.url_options)
  end
end
