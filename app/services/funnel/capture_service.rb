# frozen_string_literal: true

require "net/http"

module Funnel
  # https://posthog.com/docs/api/capture
  class CaptureService
    class RetryableError < StandardError; end
    class RejectedError < StandardError; end

    PATH = "/i/v0/e/"
    TIMEOUT_SECONDS = 5
    NETWORK_ERRORS = [SystemCallError, SocketError, IOError, Timeout::Error, OpenSSL::SSL::SSLError].freeze

    def self.call(...)
      new(...).call
    end

    def initialize(event:, distinct_id:, properties:, timestamp:, uuid:)
      @event = event
      @distinct_id = distinct_id
      @properties = properties
      @timestamp = timestamp
      @uuid = uuid
    end

    def call
      response = post
      return if response.is_a?(Net::HTTPSuccess)

      message = "PostHog answered #{response.code} for #{@event}"
      raise RetryableError, message if response.code == "429" || response.is_a?(Net::HTTPServerError)

      raise RejectedError, message
    rescue *NETWORK_ERRORS => e
      raise RetryableError, "PostHog unreachable for #{@event}: #{e.class}"
    end

    private

    def post
      uri = URI(PosthogSettings.host)
      Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                                          open_timeout: TIMEOUT_SECONDS, read_timeout: TIMEOUT_SECONDS) do |http|
        http.post(PATH, payload.to_json, "Content-Type" => "application/json")
      end
    end

    # GeoIP off: PostHog would otherwise locate every user at the server's address.
    def payload
      {
        api_key: PosthogSettings.key,
        event: @event,
        distinct_id: @distinct_id,
        timestamp: @timestamp,
        uuid: @uuid,
        properties: @properties.merge("$lib" => "vantage-ledger-server", "$geoip_disable" => true)
      }
    end
  end
end
