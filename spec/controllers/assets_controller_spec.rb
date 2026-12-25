# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetsController do
  describe "redirect_encoded_symbol" do
    # = is a valid pchar sub-delimiter (RFC 3986) and should NOT be encoded in canonical URLs.
    let(:fx_stock) { create(:stock, symbol: "CL=F") }
    # ^ is not a valid pchar character and MUST be encoded as %5E in canonical URLs.
    let(:index_stock) { create(:stock, symbol: "^GSPC") }

    context "with = encoded as %3D in the path" do
      it "redirects 301 to the canonical unencoded path" do
        request.env["PATH_INFO"] = "/instruments/CL%3DF"
        get :show, params: { symbol: fx_stock.symbol }
        expect(response).to redirect_to("/instruments/CL=F")
        expect(response).to have_http_status(:moved_permanently)
      end

      it "preserves query string on redirect" do
        request.env["PATH_INFO"] = "/instruments/CL%3DF"
        get :show, params: { symbol: fx_stock.symbol, start_date: "2024-01-01", compare_with: "AAPL" }
        expect(response).to have_http_status(:moved_permanently)
        location = URI.parse(response.location)
        expect(location.path).to eq("/instruments/CL=F")
        expect(Rack::Utils.parse_query(location.query)).to eq("start_date" => "2024-01-01", "compare_with" => "AAPL")
      end
    end

    context "with ^ encoded as %5E in the path" do
      it "does not redirect (canonical form already uses %5E)" do
        # Routing decodes %5E to ^ in params[:symbol]; the encoded PATH_INFO equals the canonical segment.
        request.env["PATH_INFO"] = "/instruments/%5EGSPC"
        get :show, params: { symbol: index_stock.symbol }
        expect(response).to have_http_status(:success)
      end
    end

    context "with an already-canonical path" do
      it "does not redirect" do
        get :show, params: { symbol: fx_stock.symbol }
        expect(response).to have_http_status(:success)
      end
    end

    context "on the indicator action with a percent-encoded symbol" do
      it "redirects 301 to the canonical path" do
        request.env["PATH_INFO"] = "/instruments/CL%3DF/indicators/sma"
        get :indicator, params: { symbol: fx_stock.symbol, kind: "sma" }
        expect(response).to redirect_to("/instruments/CL=F/indicators/sma")
        expect(response).to have_http_status(:moved_permanently)
      end
    end
  end
end
