# frozen_string_literal: true

require "rails_helper"

# The addresses whose token stands for an account stay private on every answer, the error pages' included.
RSpec.describe "Private paths" do
  include ActiveSupport::Testing::TimeHelpers

  def html = response.parsed_body

  def expect_private
    expect(response.headers["Cache-Control"]).to include("no-store")
    expect(response.headers["X-Robots-Tag"]).to eq("noindex")
    expect(html.at_css('meta[name="referrer"]')&.[]("content")).to eq("strict-origin")
    expect(html.at_css('meta[name="posthog-key"], meta[name="sentry-dsn"]')).to be_nil
  end

  before do
    shown = Rails.application.env_config.merge("action_dispatch.show_exceptions" => :all)
    allow(Rails.application).to receive(:env_config).and_return(shown)
    allow(PosthogSettings).to receive(:key).and_return("phc_test")
  end

  it "knows them by their address" do
    expect(%w[/contest /contest/me /contest/organiser/players/3 /my-letter /my-letter/confirm /unsubscribe/news/abc
              /cross-emails/confirm/abc /cross-emails/stop/abc /cross-emails/again/abc].map { PrivatePath.match?(it) })
      .to all(be(true))
    expect(%w[/ /contests /stock-picking-contest /fr/stock-picking-contest /cross-emails /my-letters]
      .map { PrivatePath.match?(it) }).to all(be(false))
  end

  it "knows them however the address is written, and leaves the public pages like them alone", :aggregate_failures do
    expect(%w[/contest.html //contest /Contest /%63ontest /fr/contest /en/contest/me /MY-LETTER.json //my-letter
              /fr/unsubscribe/news/abc /%75nsubscribe/news/abc /Cross-Emails/Stop/abc //cross-emails//confirm/abc]
      .map { PrivatePath.match?(it) }).to all(be(true))
    expect(%w[/stock-picking-contest /fr/stock-picking-contest /contests /contests/stocks.json /contest-rules
              /contest-rules.html /fr/contest-rules /my-letters /cross-emails/sent]
      .map { PrivatePath.match?(it) }).to all(be(false))
  end

  it "keeps the pages of a contest reached by another spelling private", :aggregate_failures do
    token = create(:contest).join_token
    ["/contest.html", "//contest", "/Contest", "/%63ontest", "/fr/contest"].each do |address|
      get "#{address}?token=#{token}"
      expect_private
    end
  end

  it "keeps the answers of the private pages private whatever the address" do
    allow(PrivatePath).to receive(:match?).and_return(false)
    get contest_board_path(token: create(:contest).join_token)
    expect_private
  end

  it "keeps a contest's page private" do
    get contest_board_path(token: create(:contest).join_token)
    expect_private
  end

  it "sends a player the organiser removed already to the page that says the link opens nothing", :aggregate_failures do
    contest = create(:contest)
    delete contest_organiser_player_path(999_999, token: contest.organiser_token)
    expect(response).to have_http_status(:not_found)
    expect(html.text).to include("This link opens nothing")
    expect_private
  end

  it "keeps the page of a failure private", :aggregate_failures do
    allow(Contests::BoardPage).to receive(:build).and_raise("boom")
    get contest_board_path(token: create(:contest).join_token)
    expect(response).to have_http_status(:internal_server_error)
    expect_private
  end

  it "keeps the page of too many requests private", :aggregate_failures do
    allow(Rack::Attack.configuration).to receive(:throttled?) do |request|
      request.env["rack.attack.match_data"] = { epoch_time: 0, period: 60 }
      request.path == "/contest/join"
    end
    post contest_entries_path(token: create(:contest).join_token)
    expect(response).to have_http_status(:too_many_requests)
    expect_private
  end

  it "keeps the letters' page private, found or not", :aggregate_failures do
    get my_letter_path(token: create(:letter).token)
    expect_private
    get my_letter_path(token: "made-up")
    expect_private
  end

  it "keeps the links of the emails private, found or not", :aggregate_failures do
    get "/unsubscribe/news/made-up"
    expect(response).to have_http_status(:not_found)
    expect_private
    get "/cross-emails/confirm/made-up"
    expect_private
    get cross_email_stop_path(token: create(:cross_email).stop_token)
    expect_private
  end
end
