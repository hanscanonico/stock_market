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

  context "with as many drawn in the last minute as it allows" do
    before do
      rows = Array.new(described_class::DRAWS_PER_MINUTE) do |i|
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

  it "sends the picture of older figures while another is being drawn, for a short while only" do
    fetch
    allow(SharePicture.connection).to receive(:select_value).and_call_original
    allow(SharePicture.connection).to receive(:select_value).with(/pg_try_advisory_xact_lock/).and_return(false)

    expect(fetch(picture(version: "1.20261223"))).to eq(described_class::Served.new(png: "drawn", current: false))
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

  it "reports a failure, and doesn't try again until the figures move", :aggregate_failures do
    allow(SharePictures::DrawService).to receive(:call).and_raise(RuntimeError, "no room")
    allow(Rails.error).to receive(:report)

    2.times { expect(fetch).to be_nil }

    expect(Rails.error).to have_received(:report).with(an_instance_of(RuntimeError), hash_including(handled: true)).once
    expect(SharePicture.sole.png).to be_nil
  end
end
