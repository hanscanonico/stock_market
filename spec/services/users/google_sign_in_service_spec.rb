# frozen_string_literal: true

require "rails_helper"

RSpec.describe Users::GoogleSignInService do
  subject(:result) { described_class.call(auth:, current_user:) }

  let(:auth) { google_auth }
  let(:current_user) { nil }

  context "with a user already connected to this Google account" do
    let!(:user) { create(:user, google_uid: "google-uid-1", email: "other@example.com") }

    it "signs that user in whatever the Google email is" do
      expect(result).to have_attributes(outcome: :signed_in, user:)
    end
  end

  context "with nobody known under this Google account or email" do
    it "signs up a confirmed user", :aggregate_failures do
      expect { result }.to change(User, :count).by(1)
      expect(result.outcome).to eq(:signed_up)
      expect(result.user).to have_attributes(email: "ada@example.com", google_uid: "google-uid-1", confirmed?: true)
    end

    it "sends no confirmation email" do
      expect { result }.not_to change(ActionMailer::Base.deliveries, :count)
    end
  end

  context "with a confirmed user under the Google email" do
    let!(:user) { create(:user, email: "Ada@Example.com") }

    it "refuses and leaves the password account untouched", :aggregate_failures do
      expect(result).to have_attributes(outcome: :email_taken, user: nil)
      expect(user.reload).to have_attributes(google_uid: nil)
      expect(user.valid_password?("password123")).to be(true)
    end
  end

  context "with an unconfirmed user under the Google email" do
    let!(:user) { create(:user, :unconfirmed, email: "ada@example.com") }

    it "confirms the account and discards the password set before the address was proven", :aggregate_failures do
      expect(result).to have_attributes(outcome: :signed_in, user:)
      expect(user.reload).to be_confirmed
      expect(user.valid_password?("password123")).to be(false)
    end
  end

  context "with an email Google has not verified" do
    let(:auth) { google_auth(email_verified: false) }

    before { create(:user, email: "ada@example.com") }

    it "neither connects nor creates an account", :aggregate_failures do
      expect { result }.not_to change(User, :count)
      expect(result.outcome).to eq(:unverified_email)
      expect(User.where.not(google_uid: nil)).to be_empty
    end
  end

  context "with a signed-in user" do
    let(:current_user) { create(:user, email: "me@example.com") }

    it "connects the Google account even though its email differs", :aggregate_failures do
      expect(result.outcome).to eq(:connected)
      expect(current_user.reload.google_uid).to eq("google-uid-1")
    end

    it "discards the password" do
      result

      expect(current_user.reload.valid_password?("password123")).to be(false)
    end

    it "signs in an account that is already connected to it" do
      current_user.update!(google_uid: "google-uid-1")

      expect(result.outcome).to eq(:signed_in)
    end

    context "with the Google account connected to someone else" do
      before { create(:user, google_uid: "google-uid-1") }

      it "refuses", :aggregate_failures do
        expect(result.outcome).to eq(:uid_taken)
        expect(current_user.reload.google_uid).to be_nil
      end
    end
  end
end
