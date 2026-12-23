# frozen_string_literal: true

require "rails_helper"

RSpec.describe SearchEngines::IndexNowService do
  let(:urls) { ["https://vantage-ledger.com/record-highs", "https://vantage-ledger.com/fr/record-highs"] }

  def answering(status, body: "")
    answering_one_request(status, body: body) do |url, request|
      stub_const("#{described_class}::ENDPOINT", "#{url}/indexnow")
      yield request
    end
  end

  it "sends the pages with the site's key", :aggregate_failures do
    answering(202) do |request|
      described_class.call(urls: urls)

      expect(request[:line]).to start_with("POST /indexnow ")
      expect(request[:headers]["content-type"]).to eq("application/json; charset=utf-8")
      expect(JSON.parse(request[:body])).to eq("host" => "vantage-ledger.com", "key" => described_class::KEY,
                                               "urlList" => urls)
    end
  end

  it "publishes the key where the engines look for it" do
    expect(Rails.public_path.join("#{described_class::KEY}.txt").read).to eq(described_class::KEY)
  end

  it "sends nothing without pages" do
    stub_const("#{described_class}::ENDPOINT", "#{unreachable_url}/indexnow")

    expect { described_class.call(urls: []) }.not_to raise_error
  end

  it "gives the reason of a refusal" do
    answering(403, body: %({"code":"NotVerified",\n "message":"Wait \xC3\xA9\xFF"})) do
      expect { described_class.call(urls: urls) }
        .to raise_error(described_class::SubmissionError, %(IndexNow answered 403 for 2 pages: {"code":"NotVerified", "message":"Wait é\uFFFD"}))
    end
  end

  it "raises for a refusal or an unreachable service", :aggregate_failures do
    answering(429) do
      expect { described_class.call(urls: urls) }.to raise_error(described_class::SubmissionError, /429 for 2 pages/)
    end
    stub_const("#{described_class}::ENDPOINT", "#{unreachable_url}/indexnow")
    expect { described_class.call(urls: urls) }.to raise_error(described_class::SubmissionError, /unreachable/)
  end
end
