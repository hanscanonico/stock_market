# frozen_string_literal: true

require "rails_helper"

RSpec.describe LocaleController do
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

      it "remembers the language on the account" do
        post :update, params: { locale: :fr }
        expect(user.reload.locale).to eq("fr")
      end

      it "redirects back" do
        request.env["HTTP_REFERER"] = edit_user_registration_path
        post :update, params: { locale: :fr }
        expect(response).to redirect_to(edit_user_registration_path)
      end

      it "ignores a language the site doesn't have" do
        post :update, params: { locale: :de }
        expect(user.reload.locale).to be_nil
      end
    end
  end
end
