# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceSources::YahooFixtureRecorderService do
  include ActiveSupport::Testing::TimeHelpers

  let(:http) { PriceSources::FakeYahooHttp.new }
  let(:directory) { Pathname(Dir.mktmpdir) }
  let(:cases) do
    { "pg_dividend" => { symbol: "PG", since: "2026-10-19", through: "2026-10-30" },
      "gspc_control" => { symbol: "^GSPC", control: true } }
  end

  before do
    http.answer("PG", status: 200, body: '{"chart":{"result":[{}]}}')
    http.answer("^GSPC", status: 503, body: "Service Unavailable")
    travel_to(Time.utc(2026, 11, 7, 20)) { described_class.call(http: http, directory: directory, cases: cases, pause: 0) }
  end

  after { FileUtils.rm_rf(directory) }

  def manifest
    YAML.safe_load_file(directory.join("recordings.yml"))
  end

  it "keeps each answer's body exactly as Yahoo sent it" do
    expect(directory.join("gspc_control.json").read).to eq("Service Unavailable")
  end

  it "asks for a dated window as the adapter would, ending the night after its last day" do
    expect(http.requests.first[:params]).to include(period1: 1_792_281_600, period2: 1_793_404_800)
  end

  it "asks for the control window the adapter checks" do
    expect(http.requests.last[:params]).to eq(PriceSources::YahooService::CONTROL_PARAMS)
  end

  it "notes each request with its status and the time it went out" do
    expect(manifest.fetch("pg_dividend")).to include("symbol" => "PG", "since" => "2026-10-19", "status" => 200,
                                                     "recorded_at" => "2026-11-07T20:00:00Z")
  end

  context "with every case recorded already" do
    it "asks Yahoo nothing and keeps the fixtures" do
      described_class.call(http: http, directory: directory, cases: cases, pause: 0)
      expect([http.requests.size, manifest.keys]).to eq([2, %w[pg_dividend gspc_control]])
    end
  end

  context "with a case opening as yfinance's window does" do
    let(:cases) do
      { "pg_yfinance_window" => { symbol: "PG", since: "2026-10-19", through: "2026-10-30",
                                  opens_in: "America/New_York" } }
    end

    it "asks from midnight in that zone" do
      expect(http.requests.sole[:params]).to include(period1: 1_792_382_400, period2: 1_793_404_800)
    end
  end
end
