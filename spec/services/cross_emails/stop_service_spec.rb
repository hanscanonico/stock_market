# frozen_string_literal: true

require "rails_helper"

RSpec.describe CrossEmails::StopService do
  def stopped = CrossEmailTally.where(event: "stopped").sum(:count)

  it "deletes the address of its token and counts it", :aggregate_failures do
    cross_email = create(:cross_email, :confirmed)
    other = create(:cross_email)

    described_class.call(cross_email.stop_token)

    expect(CrossEmail.all).to eq([other])
    expect(stopped).to eq(1)
  end

  it "does nothing a second time", :aggregate_failures do
    token = create(:cross_email).stop_token
    2.times { described_class.call(token) }

    expect(CrossEmail.count).to eq(0)
    expect(stopped).to eq(1)
  end

  it "does nothing for a token it doesn't know", :aggregate_failures do
    cross_email = create(:cross_email)

    [nil, "nonsense", cross_email.confirmation_token].each { |token| described_class.call(token) }

    expect(CrossEmail.all).to eq([cross_email])
    expect(stopped).to eq(0)
  end
end
