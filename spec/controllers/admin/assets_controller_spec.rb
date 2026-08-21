# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::AssetsController, type: :controller do
  let(:stock) { create(:stock) }

  describe "when user is not logged in" do
    describe "GET #index" do
      it "redirects to sign in" do
        get :index
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    describe "GET #edit" do
      it "redirects to sign in" do
        get :edit, params: { symbol: stock.symbol }
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    describe "PATCH #update" do
      it "redirects to sign in" do
        patch :update, params: { symbol: stock.symbol, asset: { custom_name: "New Name" } }
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    describe "DELETE #destroy" do
      it "redirects to sign in" do
        delete :destroy, params: { symbol: stock.symbol }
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

    describe "GET #edit" do
      it "redirects to root with alert" do
        get :edit, params: { symbol: stock.symbol }
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("You are not authorized to access this page.")
      end
    end

    describe "PATCH #update" do
      it "redirects to root with alert" do
        patch :update, params: { symbol: stock.symbol, asset: { custom_name: "New Name" } }
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("You are not authorized to access this page.")
      end
    end

    describe "DELETE #destroy" do
      it "redirects to root with alert" do
        delete :destroy, params: { symbol: stock.symbol }
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("You are not authorized to access this page.")
      end
    end
  end

  describe "when user is admin" do
    let(:admin) { create(:user, role: "admin") }

    before { sign_in admin }

    describe "GET #index" do
      let!(:stocks) { create_list(:stock, 3) }

      it "returns success" do
        get :index
        expect(response).to have_http_status(:success)
      end

      it "assigns all defined symbols from constants" do
        get :index
        expect(assigns(:symbols)).to be_an(Array)
        expect(assigns(:symbols).first).to have_key(:symbol)
        expect(assigns(:symbols).first).to have_key(:name)
        expect(assigns(:symbols).first).to have_key(:category)
        expect(assigns(:symbols).first).to have_key(:synced)
      end

      it "paginates results" do
        get :index
        expect(assigns(:pagy)).to be_present
        expect(assigns(:pagy)).to be_a(Pagy)
        expect(assigns(:pagy).page).to be_a(Integer)
      end

      context "when provided" do
        it "filters by category" do
          get :index, params: { category: "index" }
          expect(assigns(:symbols).all? { |s| s[:category] == "index" }).to be true
        end
      end

      it "respects items parameter for page size" do
        get :index, params: { items: 50 }
        expect(assigns(:pagy)).to be_present
        expect(assigns(:pagy).limit).to eq(50)
      end

      it "limits items parameter to max_items" do
        get :index, params: { items: 200 }
        expect(assigns(:pagy).limit).to eq(100) # max_items is 100
      end

      it "preserves category filter with pagination" do
        get :index, params: { category: "stock", page: 1 }
        expect(assigns(:selected_category)).to eq("stock")
        expect(assigns(:symbols).all? { |s| s[:category] == "stock" }).to be true
      end

      context "when provided" do
        it "filters by search query" do
          get :index, params: { search: "AAPL" }
          expect(assigns(:symbols).all? { |s| s[:symbol].include?("AAPL") || s[:name].downcase.include?("aapl") }).to be true
        end
      end

      it "assigns search_query from params" do
        get :index, params: { search: "AAPL" }
        expect(assigns(:search_query)).to eq("AAPL")
      end

      context "when not provided" do
        it "assigns empty search_query" do
          get :index
          expect(assigns(:search_query)).to eq("")
        end
      end

      it "filters by both search query and category" do
        get :index, params: { search: "AAPL", category: "stock" }
        expect(assigns(:symbols).all? { |s| s[:category] == "stock" }).to be true
      end
    end

    describe "GET #edit" do
      it "returns success" do
        get :edit, params: { symbol: stock.symbol }
        expect(response).to have_http_status(:success)
      end

      it "assigns the requested stock" do
        get :edit, params: { symbol: stock.symbol }
        expect(assigns(:asset)).to eq(stock)
      end
    end

    describe "PATCH #update" do
      context "with valid parameters" do
        let(:new_custom_name) { "My Custom Name" }

        it "updates the stock custom name" do
          expect do
            patch :update, params: { symbol: stock.symbol, asset: { custom_name: new_custom_name } }
          end.to change { stock.reload.custom_name }.to(new_custom_name)
        end

        it "redirects to admin stocks index" do
          patch :update, params: { symbol: stock.symbol, asset: { custom_name: new_custom_name } }
          expect(response).to redirect_to(admin_instruments_path)
        end

        it "sets a success notice" do
          patch :update, params: { symbol: stock.symbol, asset: { custom_name: new_custom_name } }
          expect(flash[:notice]).to eq("Asset custom name updated successfully.")
        end

        it "allows clearing custom name with empty string" do
          stock.update(custom_name: "Old Name")
          patch :update, params: { symbol: stock.symbol, asset: { custom_name: "" } }
          expect(stock.reload.custom_name).to be_blank
        end
      end

      context "when trying to update unauthorized attributes" do
        it "does not update symbol" do
          original_symbol = stock.symbol
          patch :update, params: { symbol: stock.symbol, asset: { symbol: "HACK", custom_name: "Test" } }
          expect(stock.reload.symbol).to eq(original_symbol)
        end

        it "does not update name" do
          original_name = stock.name
          patch :update, params: { symbol: stock.symbol, asset: { name: "Hacked Name", custom_name: "Test" } }
          expect(stock.reload.name).to eq(original_name)
        end
      end
    end

    describe "DELETE #destroy" do
      context "when destruction is successful" do
        it "deletes the stock" do
          stock_to_delete = create(:stock)
          expect do
            delete :destroy, params: { symbol: stock_to_delete.symbol }
          end.to change(Asset, :count).by(-1)
        end

        it "redirects to admin stocks index" do
          delete :destroy, params: { symbol: stock.symbol }
          expect(response).to redirect_to(admin_instruments_path)
        end

        it "sets a success notice" do
          delete :destroy, params: { symbol: stock.symbol }
          expect(flash[:notice]).to eq("Asset deleted successfully.")
        end

        it "deletes associated stock_values" do
          stock_with_values = create(:stock)
          create_list(:stock_value, 3, asset: stock_with_values)

          expect do
            delete :destroy, params: { symbol: stock_with_values.symbol }
          end.to change(Assets::Value, :count).by(-3)
        end
      end

      context "when destruction fails" do
        let!(:stock_to_fail) { create(:stock) }

        before do
          allow(Asset).to receive(:find_by_symbol!).and_return(stock_to_fail)
          allow(stock_to_fail).to receive(:destroy).and_return(false)
        end

        it "does not delete the stock" do
          expect do
            delete :destroy, params: { symbol: stock_to_fail.symbol }
          end.not_to change(Asset, :count)
        end

        it "redirects to admin stocks index" do
          delete :destroy, params: { symbol: stock_to_fail.symbol }
          expect(response).to redirect_to(admin_instruments_path)
        end

        it "sets an alert message" do
          delete :destroy, params: { symbol: stock_to_fail.symbol }
          expect(flash[:alert]).to eq("Failed to delete asset.")
        end
      end
    end

    describe "POST #sync" do
      it "queues DailyAssetUpdateJob with keyword arguments" do
        expect do
          post :sync, params: { category: "stock", only_synced: "true" }, format: :json
        end.to have_enqueued_job(DailyAssetUpdateJob)
          .with(locale: I18n.locale.to_s, category: "stock", only_synced: true, source: "admin")
      end

      it "queues DailyAssetUpdateJob for every asset without a category filter" do
        expect do
          post :sync, format: :json
        end.to have_enqueued_job(DailyAssetUpdateJob)
          .with(locale: I18n.locale.to_s, category: nil, only_synced: false, source: "admin")
      end

      it "returns JSON response with status" do
        post :sync, format: :json
        expect(response).to have_http_status(:success)
        json_response = response.parsed_body
        expect(json_response["status"]).to eq("queued")
        expect(json_response["message"]).to eq("Asset sync job has been queued")
      end
    end

    describe "POST #sync_single" do
      it "queues SingleAssetImportJob with correct parameters" do
        expect do
          post :sync_single, params: { symbol: "AAPL", name: "Apple Inc.", category: "stock" }, format: :json
        end.to have_enqueued_job(SingleAssetImportJob).with("AAPL", "Apple Inc.", "stock", anything)
      end

      it "returns JSON response with status" do
        post :sync_single, params: { symbol: "AAPL", name: "Apple Inc.", category: "stock" }, format: :json
        expect(response).to have_http_status(:success)
        json_response = response.parsed_body
        expect(json_response["status"]).to eq("queued")
        expect(json_response["message"]).to include("AAPL")
      end

      context "when missing parameters" do
        it "returns error" do
          post :sync_single, params: { symbol: "AAPL" }, format: :json
          expect(response).to have_http_status(:bad_request)
          json_response = response.parsed_body
          expect(json_response["status"]).to eq("error")
        end
      end
    end
  end

  describe "when user is not logged in" do
    describe "POST #sync" do
      it "redirects to sign in" do
        post :sync
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    describe "POST #sync_single" do
      it "redirects to sign in" do
        post :sync_single, params: { symbol: "AAPL", name: "Apple Inc.", category: "stock" }
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    describe "DELETE #destroy" do
      it "redirects to sign in" do
        delete :destroy, params: { symbol: stock.symbol }
        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe "when user is regular user (not admin)" do
    let(:user) { create(:user, role: "user") }

    before { sign_in user }

    describe "POST #sync" do
      it "redirects to root with alert" do
        post :sync
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("You are not authorized to access this page.")
      end
    end

    describe "POST #sync_single" do
      it "redirects to root with alert" do
        post :sync_single, params: { symbol: "AAPL", name: "Apple Inc.", category: "stock" }
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("You are not authorized to access this page.")
      end
    end

    describe "DELETE #destroy" do
      it "redirects to root with alert" do
        delete :destroy, params: { symbol: stock.symbol }
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("You are not authorized to access this page.")
      end
    end
  end
end
