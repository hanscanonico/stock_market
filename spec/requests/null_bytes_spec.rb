# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A null byte in a request" do
  include_context "with the error pages visitors see"

  it "is a bad request in a query, however deep", :aggregate_failures do
    ["/instruments?search=%00", "/fr/instruments?search=a%00", "/instruments/asset_options?exclude=%00",
     "/instruments?a[][b]=%00", "/instruments?a%00=1", "/users/confirmation?confirmation_token=%00"].each do |path|
      get path

      expect(response).to have_http_status(:bad_request), path
    end
  end

  it "is a bad request in a form, before anyone is signed in or written to", :aggregate_failures do
    %w[/users/sign_in /users/password].each do |path|
      post path, params: { user: { email: "a\0@example.com", password: "secret" } }

      expect(response).to have_http_status(:bad_request), path
    end
  end

  it "makes a wrong address, answered with the site's own page", :aggregate_failures do
    ["/alpha-arena/%00", "/compare/AAPL-vs-%00", "/nope?search=%00"].each do |path|
      get path

      expect(response).to have_http_status(:not_found), path
      expect(response.parsed_body.at_css("h1").text).to eq("This page doesn't exist"), path
    end
  end

  it "leaves other values alone" do
    get "/instruments?search=%2500&a[]=%20"

    expect(response).to have_http_status(:ok)
  end
end
