# frozen_string_literal: true

module Assistants
  class ConsentPage
    FIELDS = %i[redirect_uri state response_type response_mode scope code_challenge code_challenge_method].freeze

    delegate :name, :site, to: :@identity
    delegate :email, to: :@user

    def self.build(pre_auth:, user:) = new(pre_auth: pre_auth, user: user)

    def initialize(pre_auth:, user:)
      @pre_auth = pre_auth
      @user = user
      @identity = Identity.of(pre_auth.client.application)
    end

    # An app on the user's device gets the answer at a local address, or at one of its own such as cursor://.
    def on_this_device?
      destination.scheme != "https" || Doorkeeper::OAuth::Helpers::URIChecker.loopback_uri?(destination)
    end

    def destination_host = destination.host.presence || destination.scheme

    def fields
      { client_id: @pre_auth.client.uid, **FIELDS.index_with { |field| @pre_auth.public_send(field) },
        "resource[]": Array(@pre_auth.resource_indicators).first }
    end

    private

    def destination = @destination ||= URI(@pre_auth.redirect_uri)
  end
end
