# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Flipper UI", type: :request do
  let(:features_path) { "#{flipper_ui_path}/features" }

  before { Flipper.add(:example_flag) }

  context "with an admin signed in" do
    before { sign_in create(:user, role: "admin") }

    it "lists the features" do
      get features_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("example_flag")
    end

    it "refuses a change that carries no authenticity token" do
      post "#{features_path}/example_flag/boolean", params: { action: "Enable" }

      expect(response).to have_http_status(:forbidden)
      expect(Flipper.enabled?(:example_flag)).to be(false)
    end

    %w[/settings /settings/export //settings/].each do |path|
      it "has no settings page to import or export every flag (#{path})" do
        get "#{flipper_ui_path}#{path}"

        expect(response).to have_http_status(:not_found)
      end
    end

    it "has no way to post every flag to Flipper Cloud" do
      post "#{flipper_ui_path}/settings/cloud"

      expect(response).to have_http_status(:not_found)
    end
  end

  context "with a user who isn't an admin" do
    before { sign_in create(:user) }

    it "answers 404, as for a page that doesn't exist" do
      get features_path

      expect(response).to have_http_status(:not_found)
    end

    it "can't switch a feature on" do
      post "#{features_path}/example_flag/boolean", params: { action: "Enable" }

      expect(response).to have_http_status(:not_found)
      expect(Flipper.enabled?(:example_flag)).to be(false)
    end
  end

  context "while signed out" do
    it "sends the visitor to sign in" do
      get features_path

      expect(response).to redirect_to(Rails.application.routes.url_helpers.new_user_session_path)
    end

    it "can't switch a feature on" do
      post "#{features_path}/example_flag/boolean", params: { action: "Enable" }

      expect(response).to redirect_to(Rails.application.routes.url_helpers.new_user_session_path)
      expect(Flipper.enabled?(:example_flag)).to be(false)
    end
  end
end
