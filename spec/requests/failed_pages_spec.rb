# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A page that fails" do
  def html = response.parsed_body

  # The specs let such an error through, while visitors get its page.
  before do
    shown = Rails.application.env_config.merge("action_dispatch.show_exceptions" => :all)
    allow(Rails.application).to receive(:env_config).and_return(shown)
    allow(Assets::IndexPage).to receive(:build).and_raise("boom")
  end

  it "says so inside the site, and links to the same address", :aggregate_failures do
    get "/instruments", params: { search: "apple" }

    expect(response).to have_http_status(:internal_server_error)
    expect(html.at_css("h1").text).to eq("Something went wrong on our side")
    expect(html.at_css(".navbar a[href='/articles']")).to be_present
    expect(html.at_css("meta[name=robots]")["content"]).to eq("noindex")
    expect(html.at_css("main a.btn")["href"]).to eq("http://www.example.com/instruments?search=apple")
    expect(html.at_css("main a[href^=mailto]").text).to eq("support@vantage-ledger.com")
  end

  it "speaks the language of its address" do
    get "/fr/instruments"

    expect(html.at_css("h1").text).to eq("Un problème est survenu de notre côté")
  end

  it "leads to its own address in the other language", :aggregate_failures do
    { "/instruments?search=apple" => "/fr/instruments?search=apple", "/fr/instruments" => "/instruments" }.each do |path, twin|
      get path

      expect(html.at_css("footer a[hreflang]")["href"]).to eq(twin)
    end
  end

  it "leads a form back to the page that has it, on this site only", :aggregate_failures do
    allow(User).to receive(:find_for_database_authentication).and_raise("boom")

    { "http://www.example.com/users/sign_in" => "http://www.example.com/users/sign_in",
      "https://elsewhere.example/form" => "http://www.example.com/" }.each do |referer, back|
      post "/users/sign_in", params: { user: { email: "a@example.com", password: "password" } }, headers: { "Referer" => referer }

      expect(response).to have_http_status(:internal_server_error)
      expect(html.at_css("main a.btn")["href"]).to eq(back)
    end
  end

  it "answers a form sent by Turbo with a message, in a frame or not, and leaves its page alone", :aggregate_failures do
    allow(User).to receive(:find_for_database_authentication).and_raise("boom")

    [{}, { "Turbo-Frame" => "sign_in" }].each do |frame|
      post "/users/sign_in", params: { user: { email: "a@example.com", password: "password" } }, headers: by_turbo(**frame)

      expect(response).to have_http_status(:internal_server_error)
      expect(error_message.text).to start_with("Something went wrong on our side")
    end
  end

  it "takes the place of a page that a form led to: the form itself went through", :aggregate_failures do
    get "/instruments", headers: by_turbo("Referer" => "http://www.example.com/users/sign_in")

    expect(response.media_type).to eq("text/html")
    expect(html.at_css("h1").text).to eq("Something went wrong on our side")
    expect(html.at_css("main a.btn")["href"]).to eq("http://www.example.com/instruments")
  end

  it "falls back to the static page if ours fails too", :aggregate_failures do
    allow(Sentry).to receive(:capture_exception)
    allow(ErrorsController).to receive(:action).and_raise(ActiveRecord::ConnectionNotEstablished)
    get "/instruments"

    expect(response).to have_http_status(:internal_server_error)
    expect(html.css("h1, h2").map(&:text)).to eq(["Something went wrong on our side", "Un problème est survenu de notre côté"])
    expect(Sentry).to have_received(:capture_exception).with(ActiveRecord::ConnectionNotEstablished)
  end

  it "doesn't wait for the database a second time", :aggregate_failures do
    allow(ErrorsController).to receive(:action).and_call_original
    allow(Assets::IndexPage).to receive(:build).and_raise(ActiveRecord::ConnectionTimeoutError)
    get "/instruments"

    expect(html.at_css("h1").text).to eq("Something went wrong on our side")
    expect(ErrorsController).not_to have_received(:action)
  end
end
