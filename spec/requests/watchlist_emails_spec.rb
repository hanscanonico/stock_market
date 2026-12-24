# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Emails about a watchlist's big moves" do
  let(:user) { create(:user) }

  before { sign_in user }

  def notifications = response.parsed_body.at_css("[data-controller=push-notifications]")
  def chosen = response.parsed_body.at_css("select[name=percent] option[selected]")&.text

  it "are off until the user chooses a size", :aggregate_failures do
    create(:watchlist_item, user: user)
    get watchlist_path
    expect(response.parsed_body.css("select[name=percent] option").map(&:text))
      .to eq(["No email", "3% or more in a day", "5% or more in a day", "10% or more in a day"])
    expect(chosen).to be_nil
    expect(notifications).to be_nil

    patch watchlist_emails_path, params: { percent: 5 }
    expect(response).to redirect_to(watchlist_path)
    follow_redirect!
    expect(response.body).to include("We&#39;ll email you when an asset on your watchlist moves 5% or more in a day.")
    expect(chosen).to eq("5% or more in a day")
    expect(notifications.text).to include("big moves on your watchlist")
  end

  it "stop with the empty choice, or one that isn't on offer", :aggregate_failures do
    ["", "4", "5; DROP"].each do |percent|
      user.update!(watchlist_move_percent: 5)
      patch watchlist_emails_path, params: { percent: percent }

      expect(user.reload.watchlist_move_percent).to be_nil, percent
    end
  end

  it "can be set from the alerts page, which stays open", :aggregate_failures do
    get indicator_alerts_path
    expect(response.parsed_body.at_css("#watchlist-emails form")["action"]).to eq(watchlist_emails_path)

    patch watchlist_emails_path, params: { percent: 3 }, headers: { "Referer" => indicator_alerts_url }
    expect(response).to redirect_to(indicator_alerts_url)
  end

  it "need an account" do
    sign_out user
    patch watchlist_emails_path, params: { percent: 5 }

    expect(response).to redirect_to(new_user_session_path)
  end
end
