# frozen_string_literal: true

require "rails_helper"

RSpec.describe CrossEmailMailbox do
  include ActiveSupport::Testing::TimeHelpers

  describe ".confirmation_allowed?" do
    before { freeze_time }

    it "allows 3 confirmations to a mailbox in 30 days", :aggregate_failures do
      2.times { described_class.record("ann@example.com") }
      expect(described_class.confirmation_allowed?("ann@example.com")).to be(true)

      described_class.record("ann+x@example.com")
      expect(described_class.confirmation_allowed?("ann@example.com")).to be(false)
      expect(described_class.confirmation_allowed?("bob@example.com")).to be(true)
      travel(described_class::MEMORY + 1.second) { expect(described_class.confirmation_allowed?("ann@example.com")).to be(true) }
    end
  end
end
