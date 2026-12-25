# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Signup bot trap" do
  include ActiveSupport::Testing::TimeHelpers

  let(:user_params) { { email: "New@example.com", password: "password123" } }
  let(:answer) { "We sent a link to new@example.com. Open it to activate your account. If you don't see the email, check your spam folder." }

  before do
    freeze_time
    allow(Rails.configuration.x).to receive(:signup_minimum_fill_seconds).and_return(3)
  end

  def sign_up(**extra)
    post user_registration_path, params: { user: user_params, **extra }
  end

  context "with a form filled at human speed" do
    it "creates the account and says where the link was sent", :aggregate_failures do
      stamp = SignupBotTrap.stamp(now: 5.seconds.ago)

      expect { sign_up(form_stamp: stamp) }.to change(User, :count).by(1)
      expect(response).to redirect_to(root_path).and have_http_status(:see_other)
      expect(flash[:notice]).to eq(answer)
    end

    it "creates the account from a page left open for days" do
      stamp = SignupBotTrap.stamp
      travel 5.days

      expect { sign_up(form_stamp: stamp) }.to change(User, :count).by(1)
    end
  end

  shared_examples "a dropped signup" do
    it "creates no account and answers like a real signup", :aggregate_failures do
      expect { sign_up(**trap_params) }.not_to change(User, :count)
      expect(response).to redirect_to(root_path).and have_http_status(:see_other)
      expect(flash[:notice]).to eq(answer)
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
