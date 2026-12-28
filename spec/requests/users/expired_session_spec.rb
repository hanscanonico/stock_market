# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A session that expired while its page stayed open" do
  include ActiveSupport::Testing::TimeHelpers

  let(:expired) { I18n.t("devise.failure.timeout") }
  let(:member) { create(:user) }
  let(:hovering) { { "X-Sec-Purpose" => "prefetch" } }

  before do
    sign_in member
    get support_path
    travel(3.hours)
  end

  def open_page(address, headers: {})
    get address, headers: headers
    get response.location, headers: headers while response.redirect?
  end

  def message = response.parsed_body.at_css(".alert-error")&.text

  it "is announced to its reader by the next page they open", :aggregate_failures do
    open_page watchlist_path

    expect(request.path).to eq(new_user_session_path)
    expect(message).to eq(expired)
  end

  it "is in the language of that page", :aggregate_failures do
    open_page "/fr/instruments"
    expect(message).to eq("Votre session a expiré. Veuillez vous reconnecter pour continuer.")

    open_page "/fr/support"
    expect(message).to be_nil
  end

  it "isn't used up by the prices that the page goes on asking for", :aggregate_failures do
    get live_header_path
    expect(response.headers).not_to include("Set-Cookie")

    open_page watchlist_path
    expect(message).to eq(expired)
  end

  it "isn't by links that are only hovered, whose answers Turbo then leaves aside", :aggregate_failures do
    [watchlist_path, instruments_path, new_user_session_path].each do |address|
      get address, headers: hovering
      expect(response).to have_http_status(:no_content)
    end

    open_page watchlist_path
    expect(message).to eq(expired)
  end

  { "opened" => {}, "only hovered" => { "X-Sec-Purpose" => "prefetch" } }.each do |way, headers|
    it "isn't by a link to a part of the page that is #{way}", :aggregate_failures do
      open_page instruments_path, headers: { "Turbo-Frame" => "assets_content", **headers }
      expect(response.parsed_body.at_css("turbo-frame#assets_content")).to be_present

      open_page watchlist_path
      expect(message).to eq(expired)
    end
  end

  it "leaves hovered links their page until then" do
    travel_back
    get watchlist_path, headers: hovering

    expect(response).to have_http_status(:ok)
  end

  it "brings a member who signs in again back to the page they asked for" do
    open_page instruments_path

    expect(after_signing_in).to eq(["/instruments", I18n.t("devise.sessions.signed_in")])
  end

  it "doesn't bring them back to a page for signed-out visitors", :aggregate_failures do
    [new_user_session_path, new_user_registration_path, new_user_password_path(from: "email")].each do |address|
      open_page address
      expect(message).to eq(expired)
      expect(after_signing_in).to eq(["/", I18n.t("devise.sessions.signed_in")])
      travel(3.hours)
    end
  end

  def after_signing_in
    post user_session_path, params: { user: { email: member.email, password: member.password } }
    [URI(response.location).path, flash[:notice]]
  end
end
