# frozen_string_literal: true

require "rails_helper"

RSpec.describe Maintenance::SanitizeImportedUsersService do
  describe ".call" do
    let!(:admin) do
      create(:user, :with_stripe, role: "admin", email: "admin@vantage-ledger.com")
    end
    let!(:member) do
      create(:user, :with_stripe,
             email: "real.person@gmail.com",
             reset_password_token: "reset-token",
             reset_password_sent_at: 1.hour.ago,
             confirmation_token: "confirmation-token",
             unconfirmed_email: "new.email@gmail.com",
             unlock_token: "unlock-token",
             locked_at: 1.day.ago,
             failed_attempts: 3)
    end

    it "returns the number of sanitized users" do
      expect(described_class.call).to eq(2)
    end

    it "clears Stripe identifiers" do
      described_class.call

      expect(member.reload).to have_attributes(stripe_customer_id: nil, stripe_subscription_id: nil)
      expect(admin.reload).to have_attributes(stripe_customer_id: nil, stripe_subscription_id: nil)
    end

    it "keeps plans untouched so pro users stay pro" do
      described_class.call

      expect(member.reload.plan).to eq("pro")
    end

    it "resets every password to the dev password" do
      described_class.call

      expect(member.reload.valid_password?(described_class::DEV_PASSWORD)).to be(true)
      expect(admin.reload.valid_password?(described_class::DEV_PASSWORD)).to be(true)
    end

    it "anonymizes non-admin emails" do
      described_class.call

      expect(member.reload.email).to eq("user-#{member.id}@example.com")
    end

    it "keeps admin emails intact" do
      described_class.call

      expect(admin.reload.email).to eq("admin@vantage-ledger.com")
    end

    it "clears Devise tokens and lockout state" do
      described_class.call

      expect(member.reload).to have_attributes(
        reset_password_token: nil,
        reset_password_sent_at: nil,
        confirmation_token: nil,
        unconfirmed_email: nil,
        unlock_token: nil,
        locked_at: nil,
        failed_attempts: 0
      )
    end
  end
end
