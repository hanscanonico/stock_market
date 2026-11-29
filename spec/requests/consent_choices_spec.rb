# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Consent choices", type: :request do
  def counted
    sign_in create(:user, role: "admin")
    get admin_consent_choices_path
    Nokogiri::HTML(response.body).css("[data-consent-count]").to_h { |node| [node["data-consent-count"], node.text.strip] }
  end

  it "counts an acceptance and a refusal apart" do
    2.times { post consent_choices_path, params: { choice: "accepted" } }
    post consent_choices_path, params: { choice: "refused" }

    expect(response).to have_http_status(:no_content)
    expect(counted).to eq("accepted" => "2", "refused" => "1")
  end

  it "answers without setting a cookie" do
    post consent_choices_path, params: { choice: "accepted" }

    expect(response.headers["Set-Cookie"]).to be_blank
  end

  context "with a choice the banner does not offer" do
    it "refuses it and counts nothing", :aggregate_failures do
      post consent_choices_path, params: { choice: "maybe" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(counted).to eq("accepted" => "0", "refused" => "0")
    end
  end
end
