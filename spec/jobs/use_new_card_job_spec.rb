# frozen_string_literal: true

require "rails_helper"

RSpec.describe UseNewCardJob do
  include ActiveJob::TestHelper

  let(:member) { create(:user, :with_stripe) }

  def perform_with(error)
    allow(Billing::UseNewCardService).to receive(:call).with(member).and_raise(error)
    described_class.perform_now(member)
  end

  described_class::PASSING_ERRORS.each do |error|
    it "tries again after #{error}" do
      expect { perform_with(error) }.to have_enqueued_job(described_class).with(member)
    end
  end

  it "stays a failed job once Stripe refuses for good" do
    expect { perform_with(Stripe::InvalidRequestError.new("No such customer", nil)) }.to raise_error(Stripe::InvalidRequestError)
  end
end
