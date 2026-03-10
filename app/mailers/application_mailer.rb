# frozen_string_literal: true

class ApplicationMailer < ActionMailer::Base
  default from: "VantageLedger <noreply@vantage-ledger.com>"
  layout "mailer"
end
