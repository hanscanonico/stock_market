# frozen_string_literal: true

# The SDK only fails on a missing key at the first request, so check up front.
module AnthropicClient
  class MissingApiKeyError < StandardError; end

  private

  def default_anthropic_client
    raise MissingApiKeyError, "ANTHROPIC_API_KEY is not set" if ENV["ANTHROPIC_API_KEY"].blank?

    Anthropic::Client.new
  end
end
