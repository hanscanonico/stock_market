# frozen_string_literal: true

# Replies and errors of the Claude API as the SDK builds them, for the specs of what calls it.
module AnthropicReplies
  def anthropic_message(body, model:, stop_reason: "end_turn", usage: { input_tokens: 1500, output_tokens: 250 })
    Anthropic::Models::Message.new(
      id: "msg_1", type: "message", role: "assistant", model: model, stop_reason: stop_reason,
      content: [{ type: "text", text: body.is_a?(String) ? body : body.to_json }], usage: usage
    )
  end

  def anthropic_status_error(status, type, message, error_code = nil)
    error = { type: type, message: message, details: error_code && { error_code: error_code } }.compact
    Anthropic::Errors::APIStatusError.for(url: URI("https://api.anthropic.com"), status: status, headers: {},
                                          body: { type: "error", error: error }, request: nil, response: nil)
  end
end

RSpec.configure { |config| config.include AnthropicReplies }
