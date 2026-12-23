# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Market dates file" do
  it "takes its language from the path alone, whatever follows it", :aggregate_failures do
    %w[locale=xx locale= locale[]=fr locale=fr].each do |query|
      get "/market-dates.ics?#{query}"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("SUMMARY:Fed decision")
    end
  end

  it "answers a calendar app in the language of the address, with a copy that can be shared", :aggregate_failures do
    { "/market-dates.ics" => "SUMMARY:Fed decision", "/fr/market-dates.ics" => "SUMMARY:Décision de la Fed" }.each do |path, summary|
      get path, headers: { "User-Agent" => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15) AppleWebKit/605.1.15 Version/12.0 Safari/605.1.15" }

      expect(response).to have_http_status(:ok)
      expect(response.headers["Content-Type"]).to eq("text/calendar; charset=utf-8")
      expect(response.headers["Content-Disposition"]).to include("market-dates.ics")
      expect(response.headers["Cache-Control"]).to include("public")
      expect(response.headers["Set-Cookie"]).to be_nil
      expect(response.body.force_encoding("UTF-8")).to include(summary)
    end
  end

  it "tells search engines the plain address of the pages that offer it", :aggregate_failures do
    %w[/market-dates /fr/triple-witching-days].each do |path|
      get "#{path}.html"

      expect(response.body).to match(/<link[^>]*rel="canonical"[^>]*#{path}"/)
    end
  end
end
