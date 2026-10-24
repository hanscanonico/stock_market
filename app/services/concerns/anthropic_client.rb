# frozen_string_literal: true

# Builds the Anthropic SDK client for services that talk to the API. The SDK
# itself does not fail on a missing key until the first request, so we check
# up front to give rake tasks a clear error before any work is done.
module AnthropicClient
  class MissingApiKeyError < StandardError; end

  private

  def default_anthropic_client
    raise MissingApiKeyError, "ANTHROPIC_API_KEY is not set" if ENV["ANTHROPIC_API_KEY"].blank?

    Anthropic::Client.new
  end
end
