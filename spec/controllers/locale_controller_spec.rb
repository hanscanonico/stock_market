# frozen_string_literal: true

require "rails_helper"

RSpec.describe LocaleController, type: :controller do
  describe "POST #update" do
    context "when not signed in" do
      it "redirects to sign in" do
        post :update, params: { locale: :fr }
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context "when signed in" do
      let(:user) { create(:user) }
      before { sign_in user }

      it "sets locale in session for valid locale" do
        post :update, params: { locale: :fr }
        expect(session[:locale]).to eq(:fr)
      end

      it "redirects back" do
        request.env["HTTP_REFERER"] = edit_user_registration_path
        post :update, params: { locale: :fr }
        expect(response).to redirect_to(edit_user_registration_path)
      end

      it "does not set session for invalid locale" do
        post :update, params: { locale: :de }
        expect(session[:locale]).to be_nil
      end
    end
  end
end
