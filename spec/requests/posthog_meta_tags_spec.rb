# frozen_string_literal: true

require "rails_helper"

RSpec.describe "PostHog meta tags" do
  before { allow(PosthogSettings).to receive(:key).and_return("phc_test") }

  def person_meta
    response.parsed_body.at_css('meta[name="posthog-person"]')
  end

  def person_shown_to(user)
    sign_in user
    get root_path
    JSON.parse(person_meta["content"])
  end

  context "with an admin signed in" do
    it "tells the browser to tag them as internal" do
      admin = create(:user, role: :admin)

      expect(person_shown_to(admin)).to eq("$internal_or_test_user" => true, "name" => "Internal #{admin.id}")
    end
  end

  context "with an account marked internal" do
    it "tells the browser to tag them as internal" do
      user = create(:user, internal: true)

      expect(person_shown_to(user)).to eq("$internal_or_test_user" => true, "name" => "Internal #{user.id}")
    end
  end

  context "with a user signed in" do
    it "names them by their account number, without their email" do
      user = create(:user)

      expect(person_shown_to(user)).to eq("$internal_or_test_user" => false, "name" => "User #{user.id}")
    end
  end

  context "with an anonymous visitor" do
    it "leaves the person unset, since PostHog only profiles identified people" do
      get root_path

      expect(person_meta).to be_nil
    end
  end
end
