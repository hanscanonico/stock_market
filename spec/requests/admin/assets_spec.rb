# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::Assets" do
  describe "PATCH /admin/instruments/:symbol" do
    let(:asset) { create(:stock) }

    before do
      sign_in create(:user, role: "admin")
      asset.update_column(:name, "")
    end

    ["text/vnd.turbo-stream.html", "application/json"].each do |accept|
      it "answers a failed save with the form to a request accepting only #{accept}" do
        patch admin_instrument_path(asset), params: { asset: { custom_name: "Renamed" } }, headers: { "Accept" => accept }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.media_type).to eq("text/html")
        expect(response.parsed_body.at_css(".error-messages")).to be_present
        expect(asset.reload.custom_name).to be_nil
      end
    end
  end
end
