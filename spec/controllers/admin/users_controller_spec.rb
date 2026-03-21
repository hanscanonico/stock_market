# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::UsersController, type: :controller do
  describe "when user is not logged in" do
    describe "GET #index" do
      it "redirects to sign in" do
        get :index
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    describe "PATCH #update" do
      it "redirects to sign in" do
        user = create(:user)
        patch :update, params: { id: user.id, user: { plan: "pro" } }
        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe "when user is regular user (not admin)" do
    let(:user) { create(:user, role: "user") }

    before { sign_in user }

    describe "GET #index" do
      it "redirects to root with alert" do
        get :index
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("You are not authorized to access this page.")
      end
    end

    describe "PATCH #update" do
      it "redirects to root with alert" do
        other_user = create(:user)
        patch :update, params: { id: other_user.id, user: { plan: "pro" } }
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("You are not authorized to access this page.")
      end
    end
  end

  describe "when user is admin" do
    let(:admin) { create(:user, role: "admin") }

    before { sign_in admin }

    describe "GET #index" do
      it "returns success" do
        get :index
        expect(response).to have_http_status(:success)
      end

      it "assigns @users excluding current_user" do
        other_user = create(:user)
        get :index
        expect(assigns(:users)).to include(other_user)
        expect(assigns(:users)).not_to include(admin)
      end

      it "paginates results" do
        get :index
        expect(assigns(:pagy)).to be_present
        expect(assigns(:pagy)).to be_a(Pagy)
      end

      it "assigns stats counts" do
        create(:user, plan: :pro)
        create(:user, role: :admin)
        get :index
        expect(assigns(:total_users)).to be_a(Integer)
        expect(assigns(:pro_users)).to be_a(Integer)
        expect(assigns(:admin_users)).to be_a(Integer)
      end
    end

    describe "PATCH #update" do
      let(:target_user) { create(:user, plan: :free, role: :user) }

      context "with valid plan change" do
        it "updates user plan" do
          patch :update, params: { id: target_user.id, user: { plan: "pro" } },
                         format: :turbo_stream
          expect(target_user.reload.plan).to eq("pro")
        end

        it "returns turbo_stream" do
          patch :update, params: { id: target_user.id, user: { plan: "pro" } },
                         format: :turbo_stream
          expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        end
      end

      context "with valid role change" do
        it "updates user role" do
          patch :update, params: { id: target_user.id, user: { role: "admin" } },
                         format: :turbo_stream
          expect(target_user.reload.role).to eq("admin")
        end

        it "returns turbo_stream" do
          patch :update, params: { id: target_user.id, user: { role: "admin" } },
                         format: :turbo_stream
          expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        end
      end

      context "when targeting self" do
        it "raises ActiveRecord::RecordNotFound" do
          expect do
            patch :update, params: { id: admin.id, user: { plan: "pro" } },
                           format: :turbo_stream
          end.to raise_error(ActiveRecord::RecordNotFound)
        end
      end

      context "with invalid user id" do
        it "raises ActiveRecord::RecordNotFound" do
          expect do
            patch :update, params: { id: 0, user: { plan: "pro" } },
                           format: :turbo_stream
          end.to raise_error(ActiveRecord::RecordNotFound)
        end
      end
    end
  end
end
