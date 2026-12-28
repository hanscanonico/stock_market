# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A refused payment" do
  let(:member) { create(:user, :with_stripe, subscription_status: "past_due") }

  before { sign_in member }

  def bar = response.parsed_body.at_css(".offer-bar")

  it "shows on every page, in its language, and leads to the account", :aggregate_failures do
    { "/support" => "Your last payment for Pro didn't go through. See what to do",
      "/fr/support" => "Votre dernier paiement pour Pro n'est pas passé. Voir que faire" }.each do |path, text|
      get path

      expect(bar.text.squish).to eq(text)
      expect(bar.at_css("a")["href"]).to eq("/users/edit#subscription")
    end
  end

  it "leaves alone a member whose payments go through", :aggregate_failures do
    member.update!(subscription_status: "active")

    [support_path, edit_user_registration_path].each do |path|
      get path
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.text).not_to include("didn't go through")
    end
  end
end
