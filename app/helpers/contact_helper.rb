# frozen_string_literal: true

module ContactHelper
  SUPPORT_EMAIL = "support@vantage-ledger.com"

  def support_mail_to(name = nil, **)
    mail_to(SUPPORT_EMAIL, name, **)
  end
end
