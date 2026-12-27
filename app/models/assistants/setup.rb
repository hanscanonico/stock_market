# frozen_string_literal: true

module Assistants
  # What to give each assistant to add our server. With +token+, it sends that instead of asking its user to sign in.
  class Setup
    SERVER = "vantage-ledger"

    def initialize(token: nil)
      @authorization = "Bearer #{token}" if token
    end

    def address = Rails.configuration.x.mcp_address

    def claude_code_command
      header = %( --header "Authorization: #{@authorization}") if @authorization
      "claude mcp add --transport http #{SERVER} #{address}#{header}"
    end

    def codex_command = "codex mcp add #{SERVER} --url #{address}"

    def configuration
      headers = { Authorization: @authorization } if @authorization
      JSON.pretty_generate(mcpServers: { SERVER => { url: address, headers: headers }.compact })
    end
  end
end
