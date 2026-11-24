# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Signup bot trap", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user_params) { { email: "new@example.com", password: "password123", password_confirmation: "password123" } }

  before do
    freeze_time
    allow(Rails.configuration.x).to receive(:signup_minimum_fill_seconds).and_return(3)
  end

  def sign_up(**extra)
    post user_registration_path, params: { user: user_params, **extra }
  end

  context "with a form filled at human speed" do
    it "creates the account" do
      stamp = SignupBotTrap.stamp(now: 5.seconds.ago)

      expect { sign_up(form_stamp: stamp) }.to change(User, :count).by(1)
    end
  end

  shared_examples "a dropped signup" do
    it "creates no account and answers like a real signup", :aggregate_failures do
      expect { sign_up(**trap_params) }.not_to change(User, :count)
      expect(response).to redirect_to(root_path)
      expect(flash[:notice]).to eq(I18n.t("devise.registrations.signed_up_but_unconfirmed"))
      expect(ActionMailer::Base.deliveries).to be_empty
    end
  end

  context "with the honeypot filled in" do
    let(:trap_params) { { form_stamp: SignupBotTrap.stamp(now: 5.seconds.ago), website: "http://spam.example" } }

    it_behaves_like "a dropped signup"
  end

  context "with a form submitted too fast" do
    let(:trap_params) { { form_stamp: SignupBotTrap.stamp(now: 1.second.ago) } }

    it_behaves_like "a dropped signup"
  end

  context "without the form stamp" do
    let(:trap_params) { {} }

    it_behaves_like "a dropped signup"
  end

  context "with a forged form stamp" do
    let(:trap_params) { { form_stamp: "1700000000.0" } }

    it_behaves_like "a dropped signup"
  end
end
