# frozen_string_literal: true

require "rails_helper"

RSpec.describe "PostHog meta tags" do
  before { allow(PosthogSettings).to receive(:key).and_return("phc_test") }

  def internal_user_meta
    Nokogiri::HTML(response.body).at_css('meta[name="posthog-internal-user"]')
  end

  context "with an admin signed in" do
    it "tells the browser to tag them as internal" do
      sign_in create(:user, role: :admin)

      get root_path

      expect(internal_user_meta["content"]).to eq("true")
    end
  end

  context "with a user signed in" do
    it "leaves the person property alone, so a test account tagged by hand in PostHog stays tagged" do
      sign_in create(:user)

      get root_path

      expect(internal_user_meta).to be_nil
    end
  end

  context "with an anonymous visitor" do
    it "leaves the person unset, since PostHog only profiles identified people" do
      get root_path

      expect(internal_user_meta).to be_nil
    end
  end
end
