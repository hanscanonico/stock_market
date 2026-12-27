# frozen_string_literal: true

module Assistants
  # What a user reads before an assistant may act for them.
  class ConsentPage
    FIELDS = %i[redirect_uri state response_type response_mode scope code_challenge code_challenge_method].freeze

    delegate :name, :site, to: :@identity
    delegate :email, to: :@user

    # +request+ is what the assistant asks for, as Doorkeeper checked it.
    def self.build(request:, user:) = new(request: request, user: user)

    def initialize(request:, user:)
      @request = request
      @user = user
      @identity = Identity.of(request.client.application)
    end

    # An app on the user's device gets the answer at a local address, or at one of its own such as cursor://.
    def on_this_device?
      destination.scheme != "https" || Doorkeeper::OAuth::Helpers::URIChecker.loopback_uri?(destination)
    end

    def destination_host = destination.host.presence || destination.scheme

    def fields
      { client_id: @request.client.uid, **FIELDS.index_with { |field| @request.public_send(field) },
        "resource[]": Array(@request.resource_indicators).first }
    end

    private

    def destination = @destination ||= URI(@request.redirect_uri)
  end
end
