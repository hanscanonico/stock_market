# frozen_string_literal: true

class StripeWebhooksController < ActionController::Base
  skip_before_action :verify_authenticity_token

  def create
    payload    = request.body.read
    sig_header = request.env["HTTP_STRIPE_SIGNATURE"]
    secret     = Rails.application.credentials.stripe&.dig(:webhook_secret)

    event = Stripe::Webhook.construct_event(payload, sig_header, secret)
    if same_mode_as_api_key?(event)
      StripeWebhookJob.perform_later(event.to_json)
    else
      Rails.logger.warn("[StripeWebhook] Ignored #{event.id}: livemode=#{event.livemode} does not match the API key")
    end
    head :ok
  rescue JSON::ParserError, Stripe::SignatureVerificationError
    head :bad_request
  end

  private

  # A test-mode checkout names a real user in client_reference_id, so it must never reach live entitlement.
  def same_mode_as_api_key?(event)
    event.livemode == Stripe.api_key.to_s.start_with?("sk_live_", "rk_live_")
  end
end
