# frozen_string_literal: true

# To an address without an account, in the language of the page where it was left (ADR 0047). Each email has a link
# that deletes the address, and the headers that give mail apps a button of their own (RFC 8058).
class CrossEmailMailer < ApplicationMailer
  helper :application, :articles, :average_crosses, :cross_emails
  self.delivery_job = CrossEmailDeliveryJob

  def confirmation(cross_email)
    @cross_email = cross_email
    @confirm_url = cross_email_confirmation_url(token: cross_email.confirmation_token)
    deliver_to(cross_email, subject: t(".subject.#{cross_email.cross}", index: index_name))
  end

  # Sent once: the key makes Resend drop a second attempt whose answer got lost.
  def cross(cross_email, cross, result)
    @cross_email = cross_email
    @cross = cross
    @outcomes = result.outcomes.slice(cross_email.cross, :any)
    @renewal_url = cross_email_renewal_url(token: cross_email.renewal_token || CrossEmailRenewal.for(cross_email).token)
    headers("Resend-Idempotency-Key" => "cross-email-#{cross_email.id}")
    deliver_to(cross_email, subject: t(".subject.#{cross_email.cross}", index: index_name))
  end

  private

  def index_name = @cross_email.asset.processed_name

  def deliver_to(cross_email, subject:)
    @delete_url = cross_email_stop_url(token: cross_email.stop_token)
    one_click_stop(@delete_url)
    mail(to: cross_email.email, subject: subject)
  end
end
