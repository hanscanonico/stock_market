# frozen_string_literal: true

require "rails_helper"

RSpec.describe CrossEmails::RenewalService do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:index) { create(:index, symbol: "^GSPC") }
  let(:sessions) { (Date.new(2024, 1, 1)..).lazy.select(&:on_weekday?).first(330) }
  let(:renewal) { CrossEmailRenewal.new(email: "ann@example.com", symbol: "^GSPC", locale: "fr") }

  def renewed = CrossEmailTally.where(event: "renewed").sum(:count)

  before do
    freeze_time
    closes = ([100] * 210) + ([110] * 60) + ([50] * 60)
    seed_asset_values(index, sessions) { |_date, i| { open: closes[i], close: closes[i] } }
  end

  it "waits, confirmed, for the cross opposite to the last one", :aggregate_failures do
    cross_email = nil
    expect { cross_email = described_class.call(renewal) }.not_to have_enqueued_mail

    expect(cross_email).to be_persisted
    expect(CrossEmail.sole).to have_attributes(email: "ann@example.com", asset: index, golden: true,
                                               after_date: sessions.last, locale: "fr", confirmed_at: Time.current)
    expect(renewed).to eq(1)
  end

  context "with the address already waiting" do
    let!(:waiting) { create(:cross_email, asset: index, email: "ann@example.com", golden: false) }

    it "gives that row and makes no other", :aggregate_failures do
      expect(described_class.call(renewal)).to eq(waiting)

      expect(CrossEmail.sole).to eq(waiting)
      expect(renewed).to eq(0)
    end
  end

  it "makes nothing for an index it doesn't know", :aggregate_failures do
    expect(described_class.call(renewal.with(symbol: "AAPL"))).to be_nil

    expect(CrossEmail.count).to eq(0)
  end
end
