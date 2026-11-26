# frozen_string_literal: true

# The SDK only fails on a missing key at the first request, so check up front.
module AnthropicClient
  class MissingApiKeyError < StandardError; end

  ACCOUNT_ERROR_CODES = %i[
    enforced_spend_limit_reached contract_spend_limit_reached linked_organization_spend_limit_reached
    linked_organization_billing_unavailable organization_on_hold
  ].freeze
  # An empty credit balance comes back as a plain 400 with no error_code, so only its message tells it apart.
  CREDIT_BALANCE_MESSAGE = /credit balance/i

  # True for failures of the key or the account rather than of one request: every later call fails the same way.
  def self.account_failure?(error)
    case error
    when MissingApiKeyError, Anthropic::Errors::AuthenticationError, Anthropic::Errors::PaymentRequiredError
      true
    when Anthropic::Errors::APIStatusError
      error.type == :billing_error || ACCOUNT_ERROR_CODES.include?(error.error_code) ||
        error.api_message.to_s.match?(CREDIT_BALANCE_MESSAGE)
    else
      false
    end
  end

  private

  def default_anthropic_client
    raise MissingApiKeyError, "ANTHROPIC_API_KEY is not set" if ENV["ANTHROPIC_API_KEY"].blank?

    Anthropic::Client.new
  end
end
