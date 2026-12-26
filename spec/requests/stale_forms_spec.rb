# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A form whose token is no longer the session's", :forgery_protection do
  let(:user) { create(:user, password: "a long password", locale: "en") }
  let(:sign_in_form) { { user: { email: user.email, password: "a long password" } } }
  let(:its_page) { "http://www.example.com/users/sign_in" }

  def html = response.parsed_body
  def answer_to(readers) = html.at_css("turbo-stream[targets=\"#toast_container#{readers}\"]")
  def message_to(readers) = answer_to(readers).at_css(".toast-error span").text

  it "is asked for again, with a token that works", :aggregate_failures do
    post user_session_path, params: sign_in_form, headers: by_turbo
    expect(response).to have_http_status(:unprocessable_content)
    expect(message_to("[data-account='']")).to start_with("This page had been open for too long, so nothing was sent.")

    token = answer_to("[data-account='']").at_css("turbo-stream[targets='meta[name=csrf-token]'] meta[name=csrf-token]")["content"]
    post user_session_path, params: sign_in_form, headers: by_turbo("X-CSRF-Token" => token)
    expect(response).to redirect_to(root_url)
  end

  it "never signs anyone in with its password", :aggregate_failures do
    [by_turbo, by_browser].each do |headers|
      post(user_session_path, params: sign_in_form, headers:)
      expect(response).to have_http_status(:unprocessable_content)

      get edit_user_registration_path
      expect(response).to redirect_to(new_user_session_url)
    end
  end

  it "gives no token to a page drawn for another account", :aggregate_failures do
    sign_in user
    delete watchlist_item_path(0), headers: by_turbo("Referer" => "http://www.example.com/watchlist")

    others = ":not([data-account='#{user.id}'])"
    expect(message_to(others)).to eq("You signed in after opening this page, so nothing was changed. Reload the page to go on.")
    expect(answer_to(others).at_css(".toast-error a")["href"]).to eq("http://www.example.com/watchlist")
    expect(answer_to(others).css("meta")).to be_empty
    expect(answer_to("[data-account='#{user.id}']").css("meta")).to be_one
  end

  it "tells the page of a member that the session is over" do
    delete watchlist_item_path(0), headers: by_turbo

    expect(message_to(":not([data-account=''])")).to start_with("You are no longer signed in, so nothing was changed.")
  end

  it "leads back to its page without Turbo, and never to another site", :aggregate_failures do
    { its_page => its_page, "https://elsewhere.example/form" => "http://www.example.com/" }.each do |sender, page|
      post user_session_path, params: sign_in_form, headers: by_browser("Referer" => sender)

      expect(response).to have_http_status(:unprocessable_content)
      expect(html.at_css("h1").text).to eq("This could not be sent")
      expect(html.at_css("main a.btn")["href"]).to eq(page)
    end
  end

  # The browser sends it without the reader's cookies, but would keep one that we answer with.
  it "touches no session if another site sent it", :aggregate_failures do
    ["https://elsewhere.example", "null", nil].each do |origin|
      post user_session_path, params: sign_in_form, headers: by_turbo("Origin" => origin)

      expect(response).to have_http_status(:unprocessable_content)
      expect(html.at_css("h1").text).to eq("This could not be sent")
      expect(response.headers["Set-Cookie"]).to be_nil
    end
  end

  it "answers in the reader's language", :aggregate_failures do
    post user_session_path, headers: by_browser("Accept-Language" => "fr")
    expect(html.at_css("html")["lang"]).to eq("fr")
    expect(html.at_css("h1").text).to eq("L'envoi n'a pas abouti")

    post user_session_path, headers: by_turbo("Accept-Language" => "fr")
    expect(message_to("[data-account='']")).to start_with("Cette page était ouverte depuis trop longtemps")
  end

  it "gives a script the status alone", :aggregate_failures do
    post user_session_path, headers: by_browser("Accept" => "application/json")

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to be_empty
  end
end
