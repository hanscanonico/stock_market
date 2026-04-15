# frozen_string_literal: true

require "rails_helper"

RSpec.describe HoldingsController, type: :controller do
  let(:user) { create(:user) }
  let(:other_user) { create(:user) }
  let(:stock) { create(:stock) }

  describe "authentication" do
    it "redirects unauthenticated requests to sign in" do
      get :index
      expect(response).to redirect_to(new_user_session_path)
    end
  end

  describe "GET #index" do
    before { sign_in user }

    it "returns http success" do
      get :index
      expect(response).to have_http_status(:success)
    end

    it "assigns paginated holdings for current user" do
      create(:holding, user: user, asset: stock)
      get :index
      expect(assigns(:holdings)).to all(be_a(Holding))
    end

    it "assigns summary" do
      get :index
      expect(assigns(:summary)).to be_a(Hash)
      expect(assigns(:summary)).to include(:total_invested, :current_value, :gain_loss)
    end
  end

  describe "GET #asset_info" do
    before { sign_in user }

    it "returns http success with a valid symbol" do
      get :asset_info, params: { symbol: stock.symbol }
      expect(response).to have_http_status(:success)
    end

    it "assigns the asset" do
      get :asset_info, params: { symbol: stock.symbol }
      expect(assigns(:asset)).to eq(stock)
    end

    it "returns http success without a symbol" do
      get :asset_info
      expect(response).to have_http_status(:success)
    end

    it "assigns nil asset for unknown symbol" do
      get :asset_info, params: { symbol: "UNKNOWN_XYZ" }
      expect(assigns(:asset)).to be_nil
    end

    it "redirects unauthenticated requests" do
      sign_out user
      get :asset_info, params: { symbol: stock.symbol }
      expect(response).to redirect_to(new_user_session_path)
    end
  end

  describe "GET #new" do
    before { sign_in user }

    it "returns http success" do
      get :new
      expect(response).to have_http_status(:success)
    end

    it "assigns a new holding" do
      get :new
      expect(assigns(:holding)).to be_a_new(Holding)
    end

    it "assigns assets" do
      get :new
      expect(assigns(:assets)).not_to be_nil
    end
  end

  describe "POST #create" do
    before { sign_in user }

    let(:valid_params) do
      {
        holding: {
          symbol: stock.symbol,
          shares: 10,
          average_price: 100
        }
      }
    end

    context "with valid params" do
      it "creates a holding" do
        expect { post :create, params: valid_params }.to change(Holding, :count).by(1)
      end

      it "redirects to holdings index" do
        post :create, params: valid_params
        expect(response).to redirect_to(holdings_path)
      end

      it "sets the holding asset correctly" do
        post :create, params: valid_params
        holding = Holding.last
        expect(holding.asset).to eq(stock)
        expect(holding.user).to eq(user)
      end
    end

    context "with invalid asset symbol" do
      it "re-renders new with unprocessable status" do
        post :create, params: { holding: { symbol: "INVALID_SYMBOL_XYZ", shares: 10, average_price: 100 } }
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context "with invalid params" do
      it "re-renders new with unprocessable status" do
        post :create, params: { holding: { symbol: stock.symbol, shares: -1, average_price: 100 } }
        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end

  describe "GET #edit" do
    before { sign_in user }

    let!(:holding) { create(:holding, user: user, asset: stock) }

    it "returns http success" do
      get :edit, params: { id: holding.id }
      expect(response).to have_http_status(:success)
    end

    it "raises an error for another user's holding" do
      other_holding = create(:holding, user: other_user, asset: stock)
      expect { get :edit, params: { id: other_holding.id } }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "PATCH #update" do
    before { sign_in user }

    let!(:holding) { create(:holding, user: user, asset: stock, shares: 10) }

    it "updates the holding" do
      patch :update, params: { id: holding.id, holding: { shares: 20 } }
      expect(holding.reload.shares).to eq(20)
    end

    it "redirects to holdings index on success" do
      patch :update, params: { id: holding.id, holding: { shares: 20 } }
      expect(response).to redirect_to(holdings_path)
    end

    it "raises an error for another user's holding" do
      other_holding = create(:holding, user: other_user, asset: stock)
      expect { patch :update, params: { id: other_holding.id, holding: { shares: 5 } } }
        .to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "DELETE #destroy" do
    before { sign_in user }

    let!(:holding) { create(:holding, user: user, asset: stock) }

    it "destroys the holding" do
      expect { delete :destroy, params: { id: holding.id } }.to change(Holding, :count).by(-1)
    end

    it "redirects to holdings index" do
      delete :destroy, params: { id: holding.id }
      expect(response).to redirect_to(holdings_path)
    end

    it "raises an error for another user's holding" do
      other_holding = create(:holding, user: other_user, asset: stock)
      expect { delete :destroy, params: { id: other_holding.id } }
        .to raise_error(ActiveRecord::RecordNotFound)
    end
  end
end
