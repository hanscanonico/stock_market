# frozen_string_literal: true

require "net/http"

module SearchEngines
  # One submission reaches Bing, Yandex, Naver, Seznam and the others that share it: https://www.indexnow.org/documentation
  class IndexNowService
    include Callable

    class SubmissionError < StandardError; end

    ENDPOINT = "https://api.indexnow.org/indexnow"
    # Public by design: public/<key>.txt proves to the engines that the site sent the pages.
    KEY = "3a0978e245072c8728e063c3c7b26bbe"
    MAX_URLS = 10_000
    TIMEOUT_SECONDS = 10
    NETWORK_ERRORS = [SystemCallError, SocketError, IOError, Timeout::Error, OpenSSL::SSL::SSLError,
                      Net::HTTPBadResponse, Net::ProtocolError].freeze

    def initialize(urls:)
      @urls = urls
    end

    def call
      @urls.each_slice(MAX_URLS) { |urls| submit(urls) }
    end

    private

    def submit(urls)
      response = post(urls)
      return if response.is_a?(Net::HTTPSuccess)

      raise SubmissionError, "IndexNow answered #{response.code} for #{urls.size} pages: #{reason(response)}"
    rescue *NETWORK_ERRORS => e
      raise SubmissionError, "IndexNow unreachable: #{e.class}"
    end

    # A 403 is a wrong key as much as a site still being verified: only the body tells them apart.
    def reason(response)
      response.body.to_s.dup.force_encoding(Encoding::UTF_8).scrub.squish.truncate(200)
    end

    def post(urls)
      uri = URI(ENDPOINT)
      Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                                          open_timeout: TIMEOUT_SECONDS, read_timeout: TIMEOUT_SECONDS) do |http|
        http.post(uri.path, { host: URI(SeoHelper::SITE_URL).host, key: KEY, urlList: urls }.to_json,
                  "Content-Type" => "application/json; charset=utf-8")
      end
    end
  end
end
