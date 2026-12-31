# frozen_string_literal: true

require "rails_helper"

RSpec.describe CrossEmailRenewal do
  include ActiveSupport::Testing::TimeHelpers

  let(:renewal) { described_class.new(email: "ann@example.com", symbol: "^GSPC", locale: "fr") }

  it "comes back whole from its token" do
    expect(described_class.from_token(renewal.token)).to eq(renewal)
  end

  it "finds its index" do
    index = create(:index, symbol: "^GSPC")

    expect(renewal.asset).to eq(index)
  end

  it "gives nothing for a token changed, made up or missing", :aggregate_failures do
    token = renewal.token
    tampered = token.sub(/.\z/) { |last| last == "A" ? "B" : "A" }

    expect(described_class.from_token(tampered)).to be_nil
    expect(described_class.from_token("not-a-token")).to be_nil
    expect(described_class.from_token(nil)).to be_nil
  end

  it "gives nothing for a token of another purpose" do
    token = described_class.encryptor.encrypt_and_sign(renewal.to_h, purpose: :something_else)

    expect(described_class.from_token(token)).to be_nil
  end

  it "keeps the token for 30 days only, since no stop can reach it", :aggregate_failures do
    freeze_time
    token = renewal.token

    travel(29.days) { expect(described_class.from_token(token)).to eq(renewal) }
    travel(31.days) { expect(described_class.from_token(token)).to be_nil }
  end

  # Base64 of the address reads differently at each of its three possible offsets in the encoded bytes.
  def base64_forms(text)
    (0..2).map { |offset| Base64.urlsafe_encode64(("." * offset) + text, padding: false)[(offset.zero? ? 0 : 4)...-4] }
  end

  it "shows the address to no one who reads the link", :aggregate_failures do
    token = renewal.token

    expect(token).not_to include("ann@example.com")
    expect(base64_forms("ann@example.com")).to all(satisfy { |form| token.exclude?(form) })
    expect(base64_forms("ann@example.com").map { |form| form.tr("-_", "+/") }).to all(satisfy { |form| token.exclude?(form) })
  end
end
