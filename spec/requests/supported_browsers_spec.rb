# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Supported browsers" do
  windows = "Mozilla/5.0 (Windows NT 6.1; Win64; x64"
  iphone = "Mozilla/5.0 (iPhone; CPU iPhone OS %s like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko)"

  def status_for(user_agent)
    get "/privacy", headers: { "User-Agent" => user_agent }
    response.status
  end

  {
    "Chrome 109, the last for Windows 7" => "#{windows}) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/109.0.0.0 Safari/537.36",
    "Firefox 115, the last for Windows 7" => "#{windows}; rv:109.0) Gecko/20100101 Firefox/115.0",
    "an iPhone that stops at iOS 16" => "#{format(iphone, '16_7')} Version/16.6 Mobile/15E148 Safari/604.1",
    "Instagram on that iPhone" => "#{format(iphone, '16_7')} Mobile/20H19 Instagram 300.0.0.18.109",
    "Samsung's browser" => "Mozilla/5.0 (Linux; Android 13; SAMSUNG SM-S918B) AppleWebKit/537.36 (KHTML, like Gecko) " \
                           "SamsungBrowser/23.0 Chrome/115.0.0.0 Mobile Safari/537.36"
  }.each do |browser, user_agent|
    it "serves #{browser}" do
      expect(status_for(user_agent)).to eq(200)
    end
  end

  {
    "a link sent in Apple Messages" => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_11_1) AppleWebKit/601.2.4 (KHTML, like Gecko) " \
                                       "Version/9.0.1 Safari/601.2.4 facebookexternalhit/1.1 Facebot Twitterbot/1.0",
    "a link sent in Teams" => "#{windows}) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/46.0.2486.0 Safari/537.36 " \
                              "SkypeUriPreview Preview/0.5",
    "the icon in Google's results" => "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) " \
                                      "Chrome/49.0.2623.75 Safari/537.36 Google Favicon"
  }.each do |preview, user_agent|
    it "gives the page to what fetches #{preview}", :aggregate_failures do
      expect(status_for(user_agent)).to eq(200)
      expect(response.parsed_body.at_css("meta[property='og:title']")["content"]).to include("VantageLedger")
    end
  end

  it "asks for an upgrade where our scripts can't load" do
    expect(status_for("#{format(iphone, '15_8')} Version/15.6 Mobile/15E148 Safari/604.1")).to eq(406)
  end
end
