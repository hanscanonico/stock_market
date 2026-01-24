# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::BaseController, type: :controller do
  # Create a test controller to test the base controller behavior
  controller(Admin::BaseController) do
    def index
      render plain: "admin content"
    end
  end

  describe "authentication" do
    context "when user is not signed in" do
      it "redirects to sign in page" do
        get :index
        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe "authorization" do
    context "when user is signed in but not admin" do
      let(:user) { create(:user, role: :user) }

      before { sign_in user }

      it "redirects to root path" do
        get :index
        expect(response).to redirect_to(root_path)
      end

      it "shows an alert message" do
        get :index
        expect(flash[:alert]).to eq("You are not authorized to access this page.")
      end
    end

    context "when user is admin" do
      let(:admin) { create(:user, role: :admin) }

      before { sign_in admin }

      it "allows access" do
        get :index
        expect(response).to have_http_status(:ok)
      end

      it "renders the content" do
        get :index
        expect(response.body).to eq("admin content")
      end
    end
  end
end
