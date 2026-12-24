# frozen_string_literal: true

class ApplicationMailer < ActionMailer::Base
  default from: "VantageLedger <noreply@vantage-ledger.com>"
  layout "mailer"
  self.delivery_job = EmailDeliveryJob

  after_action :name_delivery

  # Every email takes the user it goes to first, and is written in the language of their account.
  def process(_email, user, *, **)
    I18n.with_locale(user.locale) { super }
  end

  def default_url_options
    super.merge(LocalizedPath.url_options)
  end

  private

  # Resend sends an email once per key and day, so an attempt whose answer got lost doesn't make two.
  def name_delivery
    headers("Resend-Idempotency-Key" => params[:delivery_id]) if params&.key?(:delivery_id)
  end

  # For an email sent again and again: a link that stops it without signing in, and the headers that give mail apps a
  # button of their own (RFC 8058).
  def recurring_mail(kind, user, subject:)
    @stop_url = unsubscription_url(kind: kind, token: RecurringEmail.new(kind: kind, user: user).token)
    headers("List-Unsubscribe" => "<#{@stop_url}>", "List-Unsubscribe-Post" => "List-Unsubscribe=One-Click")
    mail(to: user.email, subject: subject)
  end
end
