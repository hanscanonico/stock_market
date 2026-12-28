# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Pro trials" do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }

  before { travel_to(Time.zone.local(2026, 12, 27, 15)) }

  def start(from:, **) = post(pro_trial_path, headers: { "Referer" => from }, **)
  def sign_in_with_password = post(user_session_path, params: { user: { email: user.email, password: user.password } })

  context "with a signed-in free member" do
    before { login_as(user, scope: :user) }

    it "starts the trial and brings the member back to the page they were on", :aggregate_failures do
      start(from: arena_agents_url)

      expect(user.reload.pro_trial_ends_at.to_date).to eq(Date.new(2027, 1, 3))
      expect(response).to redirect_to(arena_agents_url)
      expect(flash[:notice]).to eq("Your free Pro trial is on until January 3, 2027. Nothing will be charged.")
    end

    it "brings back a screener's results, which the page's address doesn't name" do
      scan = screeners_path(indicator_kind: "rsi", threshold: "30")
      start(from: screeners_url, params: { back_to: scan })
      expect(response).to redirect_to(scan)
    end

    it "never leaves the site", :aggregate_failures do
      ["https://elsewhere.example/phish", "//elsewhere.example/phish"].each do |address|
        start(from: address, params: { back_to: address })
        expect(response).to redirect_to(root_path)
      end
    end

    it "gives the same answer to a second click", :aggregate_failures do
      answers = Array.new(2) { start(from: arena_agents_url).then { flash.to_h } }
      expect(answers.uniq.sole.keys).to eq(["notice"])
    end

    it "says it in the member's language" do
      user.update!(locale: "fr")
      start(from: saved_screeners_url)
      expect(flash[:notice]).to eq("Votre essai gratuit de Pro est actif jusqu'au 3 janvier 2027. Rien ne vous sera facturé.")
    end

    context "with the trial already taken" do
      before { user.update!(pro_trial_ends_at: 1.day.ago) }

      it "starts no second one", :aggregate_failures do
        start(from: arena_agents_url)

        expect(user.reload.pro_trial_ends_at).to eq(1.day.ago)
        expect(flash[:alert]).to eq("The free Pro trial is for accounts that have never had one, nor a Pro subscription.")
      end
    end
  end

  context "with a visitor who already has an account" do
    before { start(from: new_subscription_url) }

    it "says it once, in the language of the account", :aggregate_failures do
      user.update!(locale: "fr")
      sign_in_with_password
      expect(flash[:notice]).to eq("Votre essai gratuit de Pro est actif jusqu'au 3 janvier 2027. Rien ne vous sera facturé.")

      follow_redirect!
      get new_user_session_path
      expect(flash[:notice]).to be_nil
    end

    it "starts for one who has to choose a new password first" do
      token = user.send_reset_password_instructions
      put user_password_path, params: { user: { reset_password_token: token, password: "new-password-1" } }
      expect(user.reload).to be_pro_trial_running
    end

    it "gives no second trial to one that had it", :aggregate_failures do
      user.update!(pro_trial_ends_at: 1.day.ago)
      sign_in_with_password

      expect(user.reload.pro_trial_ends_at).to be_past
      expect(flash[:alert]).to include("for accounts that have never had one")
    end

    it "starts none the next time they come", :aggregate_failures do
      travel(61.minutes)
      sign_in_with_password

      expect(response).to redirect_to(new_subscription_path)
      expect(flash.to_h).to eq("notice" => "Signed in successfully.")
      expect(user.reload.pro_trial_ends_at).to be_nil
    end
  end

  context "with a visitor who creates an account" do
    before do
      start(from: new_subscription_url)
      post user_registration_path, params: { form_stamp: SignupBotTrap.stamp(now: 1.minute.ago),
                                             user: { email: "stranger@example.com", password: "password123" } }
    end

    it "keeps the wish on their account, and leaves none to the next one that signs in here", :aggregate_failures do
      sign_in_with_password
      expect(user.reload.pro_trial_ends_at).to be_nil
      expect(User.find_by!(email: "stranger@example.com")).to be_pro_trial_wanted
    end
  end

  context "with an account created for the trial" do
    let(:user) { create(:user, pro_trial_wanted: true) }

    it "starts at its first sign-in only", :aggregate_failures do
      sign_in_with_password
      expect(flash[:notice]).to include("is on until January 3, 2027")

      travel(8.days)
      delete destroy_user_session_path
      sign_in_with_password
      expect(flash.to_h).to eq("notice" => "Signed in successfully.")
    end
  end
end
