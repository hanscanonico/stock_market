# frozen_string_literal: true

require "rails_helper"

RSpec.describe LiveQuotes::WeekBoard do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  def asked = enqueued_jobs.select { |job| job["job_class"] == "RefreshWeekPricesJob" }.map { |job| job["arguments"] }

  it "asks once for an asset that several people look at", :aggregate_failures do
    2.times { described_class.ask("AAPL") }
    described_class.ask("MSFT")

    expect(asked).to eq([%w[AAPL], %w[MSFT]])
    expect(described_class).to be_awaited("AAPL")
  end

  it "asks again only once the prices are 15 minutes old, even without any", :aggregate_failures do
    described_class.write(live_week("GONE", []))
    travel(14.minutes) { described_class.ask("GONE") }
    expect(asked).to be_empty

    travel(16.minutes) { described_class.ask("GONE") }
    expect(asked).to eq([%w[GONE]])
  end

  it "asks for nothing during a pause" do
    LiveQuotes::Board.pause(1.minute)
    described_class.ask("AAPL")

    expect(asked).to be_empty
  end

  it "gives nothing with the switch off" do
    described_class.write(live_week("AAPL", [[1, 10.0]]))
    Flipper.disable(:live_quotes)

    expect(described_class.read("AAPL")).to be_nil
  end
end
