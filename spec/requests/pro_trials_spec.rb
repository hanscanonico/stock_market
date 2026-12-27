# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Pro trials" do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }

  before { travel_to(Time.zone.local(2026, 12, 27, 15)) }

  def start(**params) = post(pro_trial_path, params: params)

  context "with a signed-in free member" do
    before { login_as(user, scope: :user) }

    it "starts the trial and brings the member back to the page they were on", :aggregate_failures do
      start(return_to: "/alpha-arena/agents")

      expect(user.reload.pro_trial_ends_at).to eq(7.days.from_now)
      expect(response).to redirect_to("/alpha-arena/agents")
      expect(flash[:notice]).to eq("Your Pro trial has started. It ends on January 3, 2027, and nothing will be charged.")
    end

    it "goes back to the page that sent the form, without a page to return to" do
      post pro_trial_path, headers: { "Referer" => "http://www.example.com/saved_screeners" }
      expect(response).to redirect_to("http://www.example.com/saved_screeners")
    end

    it "never leaves the site" do
      start(return_to: "https://elsewhere.example/phish")
      expect(response).to redirect_to(root_path)
    end

    it "says it in the member's language" do
      user.update!(locale: "fr")
      start(return_to: "/fr/screeners")
      expect(flash[:notice]).to eq("Votre essai de Pro a commencé. Il se termine le 3 janvier 2027, et rien ne vous sera facturé.")
    end

    context "with the trial already taken" do
      before { user.update!(pro_trial_ends_at: 1.day.ago) }

      it "starts no second one", :aggregate_failures do
        start(return_to: "/alpha-arena/agents")

        expect(user.reload.pro_trial_ends_at).to eq(1.day.ago)
        expect(flash[:alert]).to eq("The free Pro trial is for accounts that have never had one, nor a Pro subscription.")
      end
    end
  end

  context "with a visitor" do
    it "asks them to sign in" do
      start
      expect(response).to redirect_to(new_user_session_path)
    end
  end
end
