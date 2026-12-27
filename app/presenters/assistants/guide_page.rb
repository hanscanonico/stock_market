# frozen_string_literal: true

module Assistants
  # The public page on connecting an AI assistant.
  class GuidePage
    LIMITS = %w[daily_assistant_call_limit daily_screener_scan_limit active_alert_limit].freeze

    attr_reader :address

    def self.build(address:) = new(address: address)

    def initialize(address:)
      @address = address
    end

    def limits = Subscriptions::PricingPage.build.rows.select { |row| LIMITS.include?(row.name) }
    def pace = Entitlement::ASSISTANT_CALLS_PER_MINUTE
    def claude_code_command = "claude mcp add --transport http vantage-ledger #{address}"
    def codex_command = "codex mcp add vantage-ledger --url #{address}"
    def cursor_configuration = JSON.pretty_generate(mcpServers: { "vantage-ledger": { url: address } })
  end
end
