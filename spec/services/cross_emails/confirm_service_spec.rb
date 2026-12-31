# frozen_string_literal: true

require "rails_helper"

RSpec.describe CrossEmails::ConfirmService do
  include ActiveSupport::Testing::TimeHelpers

  let(:cross_email) { create(:cross_email) }

  def confirmed = CrossEmailTally.where(event: "confirmed").sum(:count)

  it "confirms the address once, and counts it once", :aggregate_failures do
    freeze_time
    first = Time.current
    described_class.call(cross_email)

    travel(1.hour) do
      described_class.call(cross_email)
      described_class.call(CrossEmail.find(cross_email.id))
    end

    expect(cross_email.reload.confirmed_at).to eq(first)
    expect(confirmed).to eq(1)
  end

  it "leaves a row confirmed before as it was", :aggregate_failures do
    cross_email.update!(confirmed_at: 3.days.ago.round)

    expect { described_class.call(CrossEmail.find(cross_email.id)) }.not_to(change { cross_email.reload.confirmed_at })
    expect(confirmed).to eq(0)
  end
end
