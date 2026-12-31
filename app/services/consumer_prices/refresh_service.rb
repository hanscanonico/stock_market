# frozen_string_literal: true

require "net/http"

module ConsumerPrices
  # Stores the months of US consumer prices that the BLS published since the newest one stored (ADR 0052).
  class RefreshService
    include Callable

    class FetchError < StandardError; end

    ENDPOINT = "https://api.bls.gov/publicAPI/v1/timeseries/data/"
    SERIES_ID = PriceIndex::SERIES.fetch("USD")
    FIRST_YEAR = 1927
    # Without a registration key the API gives ten years at a time, 25 times a day.
    YEARS_A_REQUEST = 10
    TIMEOUT_SECONDS = 30
    NETWORK_ERRORS = [SystemCallError, SocketError, IOError, Timeout::Error, OpenSSL::SSL::SSLError,
                      Net::HTTPBadResponse, Net::ProtocolError, JSON::ParserError].freeze

    def initialize(today: Date.current)
      @today = today
    end

    # The number of months stored, none while the last one is already there.
    def call
      return 0 if up_to_date?

      year_ranges.sum { |years| store(fetch(years)) }
    end

    private

    def newest = @newest ||= ConsumerPrice.where(series_id: SERIES_ID).maximum(:month)

    # A month comes out in the middle of the next one, so none can be newer than the one before this.
    def up_to_date? = newest.present? && newest >= @today.beginning_of_month.prev_month

    def year_ranges
      ((newest&.year || FIRST_YEAR)..@today.year).each_slice(YEARS_A_REQUEST).map { it.first..it.last }
    end

    # Past its daily limit the API still answers 200, with a status that says so and no data.
    def fetch(years)
      response = post(years)
      raise FetchError, "BLS answered #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      body = JSON.parse(response.body)
      unless body["status"] == "REQUEST_SUCCEEDED"
        raise FetchError, "BLS refused #{years}: #{Array(body['message']).join(' ')}"
      end

      body.dig("Results", "series")&.find { it["seriesID"] == SERIES_ID }&.fetch("data", nil) ||
        raise(FetchError, "BLS sent no #{SERIES_ID} for #{years}")
    rescue *NETWORK_ERRORS => e
      raise FetchError, "BLS unreachable: #{e.class}"
    end

    def post(years)
      uri = URI(ENDPOINT)
      body = { seriesid: [SERIES_ID], startyear: years.first.to_s, endyear: years.last.to_s }.to_json
      Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                                          open_timeout: TIMEOUT_SECONDS, read_timeout: TIMEOUT_SECONDS) do |http|
        http.post(uri.path, body, "Content-Type" => "application/json")
      end
    end

    def store(data)
      rows = data.filter_map { |entry| row(entry) }
      ConsumerPrice.upsert_all(rows, unique_by: %i[series_id month]) if rows.any?
      rows.size
    end

    # A month never published, as October 2025 in the shutdown, has "-" for its value and is stored without a level.
    # M13 would be a yearly mean.
    def row(entry)
      month = entry["period"].to_s[/\AM(0[1-9]|1[0-2])\z/, 1]
      level = BigDecimal(entry["value"].to_s, exception: false)
      return unless month && (level&.positive? || entry["value"] == "-")

      { series_id: SERIES_ID, month: Date.new(entry["year"].to_i, month.to_i), level: level }
    end
  end
end
