# frozen_string_literal: true

require "rails_helper"

RSpec.describe Funnel::ActivateService do
  let(:user) { create(:user) }

  context "with a user already activated" do
    it "takes no lock, since every later item would otherwise queue on the user row" do
      user.update!(activated_at: 1.day.ago)
      allow(user).to receive(:with_lock)

      described_class.call(user:, via: "watchlist_item")

      expect(user).not_to have_received(:with_lock)
    end
  end

  context "with the user row locked by something else" do
    it "does not fail the request, whose record is already saved" do
      allow(user).to receive(:with_lock).and_raise(ActiveRecord::LockWaitTimeout)

      expect { described_class.call(user:, via: "watchlist_item") }.not_to raise_error
    end
  end
end
