# frozen_string_literal: true

require "rails_helper"

RSpec.describe "robots.txt" do
  it "gives crawlers the current rules, kept for an hour at most", :aggregate_failures do
    get "/robots.txt", headers: { "User-Agent" => "Mozilla/5.0 (compatible; bingbot/2.0)" }

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("text/plain")
    expect(response.body).to include("User-agent: *", "Disallow: /admin/", "Sitemap: https://vantage-ledger.com/sitemap.xml")
    expect(response.headers["Cache-Control"]).to eq("max-age=3600, public")
  end

  it "has no copy under public/, which would answer first" do
    expect(Rails.public_path.join("robots.txt")).not_to exist
  end
end
