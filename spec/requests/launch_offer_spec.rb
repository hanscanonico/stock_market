# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Launch offer" do
  def bar = response.parsed_body.at_css(".offer-bar")
  def words(node) = node.text.tr("\u00a0", " ").squish
  def follow_link_to(path) = get(path, headers: { "Referer" => root_url })

  describe "the bar" do
    it "waits for a visitor's second page on the site", :aggregate_failures do
      [nil, "https://www.google.com/", "https://www.example.com.evil.test/"].each do |referer|
        get support_path, headers: { "Referer" => referer }.compact

        expect(response).to have_http_status(:ok)
        expect(bar).to be_nil, referer
      end

      follow_link_to support_path
      expect(bar).to be_present
    end

    it "tells a visitor the price in their language, and leads to the plans", :aggregate_failures do
      { "/support" => ["Launch price: Pro for €5 a month instead of €9. See the plans", "/pricing"],
        "/fr/support" => ["Prix de lancement : Pro à 5 € par mois au lieu de 9 €. Voir les plans", "/fr/pricing"] }
        .each do |path, (text, plans)|
        follow_link_to path
        link = bar.at_css("a")

        expect(words(link)).to eq(text)
        expect(link["href"]).to eq(plans)
        expect(link["data-turbo-prefetch"]).to eq("false")
      end
    end

    it "comes after the way to skip the header" do
      follow_link_to support_path

      expect(response.parsed_body.at_css("body a").text).to eq("Skip to content")
    end

    it "shows to a free user, on their account page too", :aggregate_failures do
      sign_in create(:user)

      [support_path, edit_user_registration_path].each do |path|
        get path
        expect(bar).to be_present, path
      end
    end

    it "is not for a Pro user" do
      sign_in create(:user, :pro)
      follow_link_to support_path

      expect(response).to have_http_status(:ok)
      expect(bar).to be_nil
    end

    it "stays away from the pricing, sign-in and sign-up pages", :aggregate_failures do
      [new_subscription_path, new_user_session_path, new_user_registration_path].each do |path|
        follow_link_to path

        expect(response).to have_http_status(:ok)
        expect(bar).to be_nil, path
      end
    end

    it "stays away from a sign-in or sign-up form that comes back with its errors", :aggregate_failures do
      { user_session_path => { email: "nobody@example.com", password: "wrong" },
        user_registration_path => { email: "not an address", password: "short" } }.each do |path, user|
        post path, params: { user: user, form_stamp: SignupBotTrap.stamp(now: 1.minute.ago) }, headers: { "Referer" => root_url }

        expect(response).to have_http_status(:unprocessable_content)
        expect(bar).to be_nil, path
      end
    end

    it "stays away from the page that follows the checkout", :aggregate_failures do
      sign_in create(:user)
      get success_subscription_path

      expect(response).to have_http_status(:ok)
      expect(bar).to be_nil
    end

    it "stays closed for the browser that closed it, in a cookie that the server writes once for 30 days", :aggregate_failures do
      cookies[ClosedLaunchOffer::COOKIE] = ClosedLaunchOffer::BY_SCRIPT
      follow_link_to support_path
      written = Array(response.headers["Set-Cookie"]).join("\n")[/launch_offer_closed=server.*/]
      expect(bar).to be_nil
      expect(Time.zone.parse(written[/expires=([^;]+)/, 1])).to be_within(1.minute).of(30.days.from_now)

      follow_link_to support_path
      expect(bar).to be_nil
      expect(response.headers["Set-Cookie"].to_s).not_to include("launch_offer_closed")
    end
  end

  describe "the links to Pro" do
    before { sign_in user }

    let(:user) { create(:user) }

    it "name the price in the account menu and on the account page", :aggregate_failures do
      { nil => "Upgrade to Pro for €5/month", "fr" => "Passer à Pro pour 5 €/mois" }.each do |locale, text|
        user.update!(locale: locale || "en")
        get edit_user_registration_path

        expect(words(response.parsed_body.at_css(".btn-upgrade"))).to eq("✦ #{text}")
        expect(words(response.parsed_body.at_css("main a[href$='/pricing']"))).to eq(text)
      end
    end

    it "name the price where a free limit is reached" do
      create(:indicator_alert, user: user)
      get new_price_alert_path

      expect(words(response.parsed_body.at_css(".gate-notice a[href='/pricing']"))).to eq("Upgrade to Pro for €5/month")
    end
  end
end
