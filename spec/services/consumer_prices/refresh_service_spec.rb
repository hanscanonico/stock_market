# frozen_string_literal: true

require "rails_helper"

RSpec.describe ConsumerPrices::RefreshService do
  let(:today) { Date.new(2026, 1, 14) }

  def answer(data, status: "REQUEST_SUCCEEDED", message: [])
    { status: status, message: message,
      Results: { series: [{ seriesID: "CUUR0000SA0", data: data }] } }.to_json
  end

  def month(year, number, value) = { year: year.to_s, period: format("M%02d", number), value: value, footnotes: [{}] }

  def answering(body, &)
    answering_one_request(200, body: body) do |url, request|
      stub_const("#{described_class}::ENDPOINT", "#{url}/publicAPI/v1/timeseries/data/")
      yield request
    end
  end

  def stored = ConsumerPrice.order(:month).pluck(:month, :level).map { |date, level| [date.iso8601, level&.to_f] }

  context "with months already stored" do
    before { store_us_prices(Date.new(2025, 9), [324.8]) }

    it "asks for the years since the newest and stores the months published", :aggregate_failures do
      skipped = { year: "2025", period: "M10", value: "-", footnotes: [{ code: "X", text: "Data unavailable" }] }
      data = [month(2025, 12, "324.054"), month(2025, 11, "324.122"), skipped, { year: "2025", period: "M13", value: "322.0" }]

      answering(answer(data)) do |request|
        expect(described_class.call(today: today)).to eq(3)

        expect(request[:line]).to start_with("POST /publicAPI/v1/timeseries/data/ ")
        expect(JSON.parse(request[:body])).to eq("seriesid" => ["CUUR0000SA0"], "startyear" => "2025", "endyear" => "2026")
      end
      expect(stored).to eq([["2025-09-01", 324.8], ["2025-10-01", nil], ["2025-11-01", 324.122], ["2025-12-01", 324.054]])
    end

    it "stores nothing from an answer past the daily limit", :aggregate_failures do
      refusal = answer([], status: "REQUEST_NOT_PROCESSED", message: ["The daily threshold has been reached."])

      answering(refusal) do
        expect { described_class.call(today: today) }
          .to raise_error(described_class::FetchError, "BLS refused 2025..2026: The daily threshold has been reached.")
      end
      expect(stored).to eq([["2025-09-01", 324.8]])
    end

    it "takes a level that the office corrects" do
      answering(answer([month(2025, 9, "324.9")])) { described_class.call(today: today) }

      expect(stored).to eq([["2025-09-01", 324.9]])
    end

    it "fails without the series" do
      answering({ status: "REQUEST_SUCCEEDED", Results: { series: [] } }.to_json) do
        expect { described_class.call(today: today) }.to raise_error(described_class::FetchError, /no CUUR0000SA0/)
      end
    end
  end

  it "asks nothing once the month before is stored" do
    store_us_prices(Date.new(2025, 12), [324.054])
    stub_const("#{described_class}::ENDPOINT", "#{unreachable_url}/data/")

    expect(described_class.call(today: today)).to eq(0)
  end

  it "fails with the office out of reach" do
    stub_const("#{described_class}::ENDPOINT", "#{unreachable_url}/data/")

    expect { described_class.call(today: today) }.to raise_error(described_class::FetchError, /BLS unreachable/)
  end

  context "without any month stored" do
    it "starts in 1927, ten years at a time, and keeps what came before a failure", :aggregate_failures do
      stub_const("#{described_class}::TIMEOUT_SECONDS", 0.5)

      answering(answer([month(1927, 1, "17.5")])) do |request|
        expect { described_class.call(today: Date.new(1937, 2, 1)) }.to raise_error(described_class::FetchError)

        expect(JSON.parse(request[:body]).values_at("startyear", "endyear")).to eq(%w[1927 1936])
      end
      expect(stored).to eq([["1927-01-01", 17.5]])
    end
  end
end
