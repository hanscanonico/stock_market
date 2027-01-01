# frozen_string_literal: true

require "rails_helper"

RSpec.describe SharePictures::FetchService do
  include ActiveSupport::Testing::TimeHelpers

  let(:card) { SharePictures::Card.new(title: "NVIDIA", dates: "Dec 22, 2026", sentence: "It rose.") }

  def picture(subject = "NVDA", version: "1.20261222", drawn: card)
    instance_double(SharePictures::InstrumentPicture, kind: "instrument", subject: subject, version: version, card: drawn)
  end

  def fetch(shown = picture) = described_class.call(picture: shown, view: ApplicationController.helpers)

  before { allow(SharePictures::DrawService).to receive(:call).and_return("drawn") }

  context "when they move" do
    it "draws a picture once for the same figures, once more", :aggregate_failures do
      2.times { expect(fetch).to eq(described_class::Served.new(png: "drawn", current: true)) }
      fetch(picture(version: "1.20261223"))

      expect(SharePictures::DrawService).to have_received(:call).twice
      expect(SharePicture.sole).to have_attributes(version: "1.20261223", locale: "en")
    end
  end

  it "keeps each language's picture apart" do
    fetch
    I18n.with_locale(:fr) { fetch }

    expect(SharePicture.pluck(:locale)).to contain_exactly("en", "fr")
  end

  context "with 20 stock pages drawn in the last minute" do
    before do
      rows = Array.new(20) do |i|
        { kind: "instrument", subject: "S#{i}", locale: "en", version: "1", png: "x", created_at: 50.seconds.ago, updated_at: 50.seconds.ago }
      end
      SharePicture.insert_all(rows)
    end

    it "draws no more" do
      expect([fetch, SharePicture.where(subject: "NVDA").count]).to eq([nil, 0])
    end

    it "draws again once the oldest is a minute old" do
      travel 11.seconds

      expect(fetch&.png).to eq("drawn")
    end
  end

  context "with another picture being drawn" do
    let(:connection) { SharePicture.connection }

    before do
      allow(connection).to receive(:select_value).and_call_original
      allow(connection).to receive(:select_value).with(/pg_try_advisory_xact_lock/).and_return(false)
    end

    it "waits up to 2 seconds for it, then sends what it drew", :aggregate_failures do
      allow(connection).to receive(:select_value).with(/pg_advisory_xact_lock\(/) do
        SharePicture.create!(kind: "instrument", subject: "NVDA", locale: "en", version: "1.20261222", png: "theirs")
      end

      expect(fetch).to eq(described_class::Served.new(png: "theirs", current: true))
      expect(connection).to have_received(:select_value).with(/lock_timeout = '2s'/)
      expect(SharePictures::DrawService).not_to have_received(:call)
    end

    it "sends the picture of older figures once the wait is over, for a short while only", :aggregate_failures do
      SharePicture.create!(kind: "instrument", subject: "NVDA", locale: "en", version: "1.20261221", png: "older")
      allow(connection).to receive(:select_value).with(/pg_advisory_xact_lock\(/).and_raise(ActiveRecord::LockWaitTimeout)
      allow(Rails.error).to receive(:report)

      expect(fetch).to eq(described_class::Served.new(png: "older", current: false))
      expect(SharePicture.sole).to have_attributes(version: "1.20261221", failed_at: nil)
      expect(Rails.error).not_to have_received(:report)
    end

    it "lets one request of a process wait, and answers the others at once", :aggregate_failures do
      described_class::WAITING.acquire
      expect(fetch).to be_nil
      expect(connection).not_to have_received(:select_value).with(/pg_advisory_xact_lock\(/)
    ensure
      described_class::WAITING.release
    end
  end

  it "lets a hung drawing hold the lock for 30 seconds at most" do
    allow(SharePicture.connection).to receive(:select_value).and_call_original
    fetch

    expect(SharePicture.connection).to have_received(:select_value).with(/idle_in_transaction_session_timeout = '30s'/)
  end

  context "with stock pages drawn up to their share of the minute" do
    before do
      rows = Array.new(20) do |i|
        { kind: "instrument", subject: "S#{i}", locale: "en", version: "1", png: "x", created_at: 10.seconds.ago, updated_at: 10.seconds.ago }
      end
      SharePicture.insert_all(rows)
    end

    it "still draws a test, whose share is its own" do
      test = instance_double(SharePictures::BacktestPicture, kind: "backtest", subject: "abc", version: "1.1", card: card)

      expect(fetch(test)&.png).to eq("drawn")
    end
  end

  context "with 10 tests drawn in the last minute" do
    before do
      rows = Array.new(10) do |i|
        { kind: "backtest", subject: "T#{i}", locale: "en", version: "1", png: "x", created_at: 10.seconds.ago, updated_at: 10.seconds.ago }
      end
      SharePicture.insert_all(rows)
    end

    it "draws no more tests, but still a stock", :aggregate_failures do
      test = instance_double(SharePictures::BacktestPicture, kind: "backtest", subject: "abc", version: "1.1", card: card)

      expect(fetch(test)).to be_nil
      expect(fetch&.png).to eq("drawn")
    end
  end

  it "keeps the newest of a kind, up to its limit" do
    stub_const("SharePicture::KEPT", SharePicture::KEPT.merge("instrument" => 2))
    %w[AAPL MSFT NVDA].each_with_index do |symbol, i|
      travel_to(Time.zone.local(2026, 12, 22, 10, i)) { fetch(picture(symbol)) }
    end

    expect(SharePicture.pluck(:subject)).to contain_exactly("MSFT", "NVDA")
  end

  it "marks figures with nothing to draw, and doesn't try them again", :aggregate_failures do
    2.times { expect(fetch(picture(drawn: nil))).to be_nil }

    expect(SharePicture.sole.png).to be_nil
    expect(SharePictures::DrawService).not_to have_received(:call)
  end

  context "with a failure while drawing" do
    before do
      allow(SharePictures::DrawService).to receive(:call).and_raise(RuntimeError, "no room")
      allow(Rails.error).to receive(:report)
    end

    it "reports it, and tries again an hour later", :aggregate_failures do
      2.times { expect(fetch).to be_nil }
      travel 61.minutes
      fetch

      expect(Rails.error).to have_received(:report).with(an_instance_of(RuntimeError), hash_including(handled: true)).twice
    end

    it "keeps the picture of older figures, and sends it meanwhile", :aggregate_failures do
      SharePicture.create!(kind: "instrument", subject: "NVDA", locale: "en", version: "1.20261221", png: "older")

      2.times { expect(fetch).to eq(described_class::Served.new(png: "older", current: false)) }
      expect(SharePicture.sole).to have_attributes(version: "1.20261221", png: "older")
      expect(SharePictures::DrawService).to have_received(:call).once
    end
  end
end
