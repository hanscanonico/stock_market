# frozen_string_literal: true

module ContactHelper
  SUPPORT_EMAIL = "support@vantage-ledger.com"

  def support_mail_to(**)
    mail_to(SUPPORT_EMAIL, **)
  end
end
