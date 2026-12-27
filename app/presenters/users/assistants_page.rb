# frozen_string_literal: true

module Users
  class AssistantsPage
    # Stands for a token in the examples: Turbo keeps a copy of them, unlike of the new token.
    PLACEHOLDER = "YOUR_TOKEN"

    attr_reader :secret, :token

    # +token+ is the one being named, +secret+ that of the one just created.
    def self.build(user:, secret: nil, token: AccessToken.new)
      new(user: user, secret: secret, token: token)
    end

    def initialize(user:, secret:, token:)
      @user = user
      @secret = secret
      @token = token
    end

    def connections = @connections ||= Assistants::Connection.of(@user)
    def tokens = @tokens ||= AccessToken.where(user: @user).newest_first.to_a

    def daily_limit = Entitlement.daily_assistant_call_limit(@user)
    def pace = Entitlement::ASSISTANT_CALLS_PER_MINUTE
    def calls_today = AssistantUsage.today(@user)

    def setup = @setup ||= Assistants::Setup.new(token: PLACEHOLDER)
  end
end
