# frozen_string_literal: true

module PriceSources
  # Yahoo answers 429 to any TLS fingerprint but a browser's, so requests go through Chrome-impersonating libcurl.
  # The native library loads on the first request, never at boot (ADR 0010).
  class ImpersonatedHttpService
    class RefusedError < StandardError; end

    Response = Data.define(:status, :body)

    BROWSER = "chrome142"
    # Chrome's value: impersonation sends the header but libcurl decodes only what this option names.
    ACCEPT_ENCODING = "gzip, deflate, br, zstd"
    CONNECT_TIMEOUT = 10
    TIMEOUT = 60

    def self.library_version
      require "ethon_impersonate"
      EthonImpersonate::Curl.version
    end

    def get(url, params:, timeout: TIMEOUT)
      raise RefusedError, "no live request under RAILS_ENV=test: #{url}" if Rails.env.test?

      require "ethon_impersonate"
      perform(url, params, timeout)
    end

    private

    def perform(url, params, timeout)
      easy = EthonImpersonate::Easy.new
      raise FetchError, "#{url}: libcurl-impersonate refused #{BROWSER}" unless easy.impersonate(BROWSER).zero?

      easy.http_request(url, :get, params: params, accept_encoding: ACCEPT_ENCODING, timeout: timeout,
                                   connecttimeout: [CONNECT_TIMEOUT, timeout].min)
      code = easy.perform
      raise FetchError, "#{url}: #{EthonImpersonate::Curl.easy_strerror(code)}" unless code == :ok

      Response.new(status: easy.response_code, body: easy.response_body.dup.force_encoding(Encoding::UTF_8))
    ensure
      easy&.cleanup
    end
  end
end
