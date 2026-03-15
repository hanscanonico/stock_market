# frozen_string_literal: true

# rubocop:disable Rails/ApplicationController
class StripeWebhooksController < ActionController::Base
  # rubocop:enable Rails/ApplicationController
  skip_before_action :verify_authenticity_token

  def create
    payload    = request.body.read
    sig_header = request.env["HTTP_STRIPE_SIGNATURE"]
    secret     = Rails.application.credentials.stripe&.dig(:webhook_secret)

    event = Stripe::Webhook.construct_event(payload, sig_header, secret)
    StripeWebhookJob.perform_later(event.to_json)
    head :ok
  rescue JSON::ParserError, Stripe::SignatureVerificationError
    head :bad_request
  end
end
