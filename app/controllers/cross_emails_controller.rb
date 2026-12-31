# frozen_string_literal: true

# A visitor leaves an address for one email at an index's next cross (ADR 0047). Every outcome but a typo or a full
# day's mail gives the same answer, so the form tells nobody which addresses wait.
class CrossEmailsController < ApplicationController
  def create
    return redirect_to(sent_cross_emails_path, status: :see_other) if SignupBotTrap.tripped?(params)

    case CrossEmails::RequestService.call(email: params[:email], symbol: params[:symbol].to_s, locale: I18n.locale)
    when :sent then redirect_to sent_cross_emails_path, status: :see_other
    when :busy then redirect_back_or_to average_crosses_path, alert: t("cross_emails.busy"), status: :see_other
    else redirect_back_or_to average_crosses_path, alert: t("cross_emails.invalid"), status: :see_other
    end
  end

  def sent; end
end
