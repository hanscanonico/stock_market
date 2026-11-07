# frozen_string_literal: true

# Yahoo's recorded answers (bin/rails yahoo:record_fixtures): recordings.yml notes each request, and the JSON
# file of the same name holds the body Yahoo sent back.
module YahooChartFixtures
  def yahoo_recording(name)
    @yahoo_recordings ||= YAML.safe_load(file_fixture("yahoo_chart/recordings.yml").read)
    @yahoo_recordings.fetch(name)
  end

  def yahoo_body(name)
    file_fixture("yahoo_chart/#{name}.json").read
  end

  def yahoo_chart(name)
    JSON.parse(yahoo_body(name), allow_nan: true).dig("chart", "result", 0)
  end

  def yahoo_now(name)
    recording = yahoo_recording(name)
    Time.zone.at(recording.dig("params", "period2") || Time.zone.parse(recording.fetch("recorded_at")).to_i)
  end

  def yahoo_since(name)
    yahoo_recording(name)["since"]&.then { |date| Date.parse(date) }
  end
end

RSpec.configure { |config| config.include YahooChartFixtures }
