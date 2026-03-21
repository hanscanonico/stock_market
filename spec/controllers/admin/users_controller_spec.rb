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

      it "assigns stats counts with accurate values" do
        create(:user, plan: :pro)
        create(:user, plan: :pro)
        create(:user, plan: :free)
        get :index
        expect(assigns(:pro_users)).to eq(2)
        expect(assigns(:total_users)).to eq(User.count)
        expect(assigns(:admin_users)).to eq(User.where(role: :admin).count)
      end

      it "returns users ordered newest first" do
        older_user = create(:user, created_at: 2.days.ago)
        newer_user = create(:user, created_at: 1.day.ago)
        get :index
        expect(assigns(:users).to_a.index(newer_user)).to be < assigns(:users).to_a.index(older_user)
      end

      it "respects items param for pagination limit" do
        create_list(:user, 5)
        get :index, params: { items: 2 }
        expect(assigns(:pagy).limit).to eq(2)
      end

      it "returns correct slice on page 2" do
        create_list(:user, 4)
        get :index, params: { items: 2, page: 2 }
        expect(assigns(:pagy).page).to eq(2)
        expect(assigns(:users).count).to be <= 2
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

        it "returns http status ok" do
          patch :update, params: { id: target_user.id, user: { plan: "pro" } },
                         format: :turbo_stream
          expect(response).to have_http_status(:ok)
        end

        it "returns turbo_stream" do
          patch :update, params: { id: target_user.id, user: { plan: "pro" } },
                         format: :turbo_stream
          expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        end

        it "includes user row dom id in response body" do
          patch :update, params: { id: target_user.id, user: { plan: "pro" } },
                         format: :turbo_stream
          expect(response.body).to include("user_row_#{target_user.id}")
        end

        context "with views rendered" do
          render_views

          it "includes user email in toast response body" do
            patch :update, params: { id: target_user.id, user: { plan: "pro" } },
                           format: :turbo_stream
            expect(response.body).to include(target_user.email)
          end
        end
      end

      context "with strong parameter protection" do
        it "does not update email" do
          original_email = target_user.email
          patch :update, params: { id: target_user.id, user: { plan: "pro", email: "hacked@example.com" } },
                         format: :turbo_stream
          expect(target_user.reload.email).to eq(original_email)
        end

        it "does not update stripe_customer_id" do
          patch :update, params: { id: target_user.id, user: { role: "admin", stripe_customer_id: "cus_xxx" } },
                         format: :turbo_stream
          expect(target_user.reload.stripe_customer_id).to be_nil
        end
      end

      context "with invalid enum value" do
        it "raises ArgumentError for invalid plan" do
          expect do
            patch :update, params: { id: target_user.id, user: { plan: "invalid_plan" } },
                           format: :turbo_stream
          end.to raise_error(ArgumentError)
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
