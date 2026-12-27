# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Pro trials" do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }

  before { travel_to(Time.zone.local(2026, 12, 27, 15)) }

  def start(from:) = post(pro_trial_path, headers: { "Referer" => from })

  context "with a signed-in free member" do
    before { login_as(user, scope: :user) }

    it "starts the trial and brings the member back to the page they were on", :aggregate_failures do
      start(from: arena_agents_url)

      expect(user.reload.pro_trial_ends_at).to eq(7.days.from_now)
      expect(response).to redirect_to(arena_agents_url)
      expect(flash[:notice]).to eq("Your Pro trial has started. It ends on January 3, 2027, and nothing will be charged.")
    end

    it "never leaves the site" do
      start(from: "https://elsewhere.example/phish")
      expect(response).to redirect_to(root_path)
    end

    it "says it in the member's language" do
      user.update!(locale: "fr")
      start(from: saved_screeners_url)
      expect(flash[:notice]).to eq("Votre essai de Pro a commencé. Il se termine le 3 janvier 2027, et rien ne vous sera facturé.")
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

  context "with a visitor" do
    it "asks them to sign in" do
      start(from: root_url)
      expect(response).to redirect_to(new_user_session_path)
    end
  end
end
