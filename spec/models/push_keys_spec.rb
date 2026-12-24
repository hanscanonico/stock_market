# frozen_string_literal: true

require "rails_helper"

RSpec.describe PushKeys do
  # The browser holds the public key, and refuses what another one signed.
  it "signs what its public key can check", :aggregate_failures do
    headers = WebPush::Request.new(subscription: { endpoint: "https://web.push.apple.com/abc" }, vapid: described_class.vapid).headers
    token, key = headers["Authorization"].match(/t=(.+),k=(.+)/).captures
    curve = WebPush::VapidKey.from_keys(described_class.public_key, described_class.private_key).curve
    claims, = JWT.decode(token, curve, true, algorithm: "ES256")

    expect(key).to eq(described_class.public_key)
    expect(claims).to include("aud" => "https://web.push.apple.com", "sub" => "mailto:support@vantage-ledger.com")
    expect(described_class.public_key).to match(PushSubscription.validators_on(:p256dh).sole.options[:with])
  end

  it "stays the same as long as the app's secret does", :aggregate_failures do
    first = described_class.vapid
    expect(described_class.vapid).to eq(first)

    allow(Rails.application).to receive(:key_generator).and_return(ActiveSupport::KeyGenerator.new("another secret"))
    expect(described_class.public_key).not_to eq(first[:public_key])
  end
end
