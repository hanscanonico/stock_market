# frozen_string_literal: true

module Assistants
  # Keeps what an assistant says of itself. Nothing vouches for it: the consent page says so (ADR 0035).
  class RegistrationService
    include Callable

    MOST_REDIRECT_URIS = 10
    LONGEST_REDIRECT_URI = 500
    LONGEST_NAME = 60
    # Control characters, line breaks and changes of writing direction, which could disguise a name.
    UNDISPLAYABLE = /[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]/

    Result = Data.define(:assistant, :error, :reason)

    def initialize(name:, redirect_uris:)
      @name = name
      @redirect_uris = redirect_uris
    end

    def call
      return refuse("invalid_redirect_uri", "redirect_uris must list 1 to #{MOST_REDIRECT_URIS} URIs.") unless listed?

      assistant = Doorkeeper::Application.new(name: displayed_name, redirect_uri: @redirect_uris.join("\n"),
                                              scopes: "assistant", confidential: false)
      return Result.new(assistant: assistant, error: nil, reason: nil) if assistant.save

      refuse("invalid_redirect_uri", assistant.errors.full_messages.to_sentence)
    end

    private

    def listed?
      @redirect_uris.is_a?(Array) && @redirect_uris.size.between?(1, MOST_REDIRECT_URIS) &&
        @redirect_uris.all? { |uri| uri.is_a?(String) && uri.match?(/\A\S+\z/) && uri.size <= LONGEST_REDIRECT_URI }
    end

    def displayed_name
      name = @name.is_a?(String) ? @name.scrub("").gsub(UNDISPLAYABLE, " ").squish.first(LONGEST_NAME) : ""
      name.presence || URI(@redirect_uris.first).host.presence || "?"
    rescue URI::InvalidURIError
      "?"
    end

    def refuse(error, reason) = Result.new(assistant: nil, error: error, reason: reason)
  end
end
