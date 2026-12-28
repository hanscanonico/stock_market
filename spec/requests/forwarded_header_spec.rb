# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Requests with a Forwarded header of their own" do
  def visit_with(forwarded)
    get "/about", headers: { "X-Forwarded-For" => "2600:1900:0:2100::1701", "Forwarded" => forwarded }
  end

  it "answers a client that hides its address in it" do
    visit_with('for="_aed952c3-1395-4818-911d-5d35401bff41"')

    expect(response).to have_http_status(:ok)
  end

  it "keeps the address that Cloudflare saw" do
    visit_with("for=203.0.113.9")

    expect(request.remote_ip).to eq("2600:1900:0:2100::1701")
    expect(Rack::Attack::Request.new(request.env).ip).to eq("2600:1900:0:2100::1701")
  end
end
