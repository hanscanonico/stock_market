# frozen_string_literal: true

module Users
  class AssistantsPage
    # Stands for a token in the examples: Turbo keeps a copy of them, unlike of the new token.
    PLACEHOLDER = "YOUR_TOKEN"

    attr_reader :address, :secret, :token

    # +token+ is the one being named, +secret+ that of the one just created.
    def self.build(user:, address:, secret: nil, token: AccessToken.new)
      new(user: user, address: address, secret: secret, token: token)
    end

    def initialize(user:, address:, secret:, token:)
      @user = user
      @address = address
      @secret = secret
      @token = token
    end

    def connections = @connections ||= Assistants::Connection.of(@user)
    def tokens = @tokens ||= AccessToken.where(user: @user).newest_first.to_a

    def daily_limit = Entitlement.daily_assistant_call_limit(@user)
    def pace = Entitlement::ASSISTANT_CALLS_PER_MINUTE
    def calls_today = AssistantUsage.today(@user)

    def command
      %(claude mcp add --transport http vantage-ledger #{address} --header "Authorization: Bearer #{PLACEHOLDER}")
    end

    def configuration
      JSON.pretty_generate(
        mcpServers: { "vantage-ledger": { url: address, headers: { Authorization: "Bearer #{PLACEHOLDER}" } } }
      )
    end
  end
end
