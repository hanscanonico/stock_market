# frozen_string_literal: true

module Assistants
  class ConsentPage
    FIELDS = %i[redirect_uri state response_type response_mode scope code_challenge code_challenge_method].freeze

    delegate :name, to: :@identity
    delegate :email, to: :@user

    def self.build(pre_auth:, user:) = new(pre_auth: pre_auth, user: user)

    def initialize(pre_auth:, user:)
      @pre_auth = pre_auth
      @user = user
      @identity = Identity.of(pre_auth.client.application)
    end

    def title = text(:title)
    def introduction = text(:introduction)
    def rights = %i[read write never].map { |right| I18n.t("assistant_rights.#{right}") }
    def destination = I18n.t("assistant_consent.destination.#{on_this_device? ? 'device' : 'site'}", host: host)

    def fields
      { client_id: @pre_auth.client.uid, **FIELDS.index_with { |field| @pre_auth.public_send(field) },
        "resource[]": Array(@pre_auth.resource_indicators).first }
    end

    private

    # The name alone is no headline for an app that chose it, as nothing vouches for it.
    def text(part)
      I18n.t("assistant_consent.#{part}.#{@identity.site ? 'known' : 'unknown'}", name: name, site: @identity.site)
    end

    # An app on the user's device gets the answer at a local address, or at one of its own such as cursor://.
    def on_this_device?
      redirect.scheme != "https" || Doorkeeper::OAuth::Helpers::URIChecker.loopback_uri?(redirect)
    end

    def host = redirect.host.presence || redirect.scheme
    def redirect = @redirect ||= URI(@pre_auth.redirect_uri)
  end
end
