# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Investment Simulation Rate Limiting" do
  include Warden::Test::Helpers

  let(:stock) { create(:stock, name: "Test Stock", symbol: "TST") }

  before do
    create(:stock_value, asset: stock, date: 2.months.ago, close: 100.0)
    create(:stock_value, asset: stock, date: 1.month.ago, close: 110.0)
  end

  def set_simulation_cookie(count:, date: Date.current.to_s)
    page.driver.browser.set_cookie(
      "investment_simulation_count=#{URI.encode_www_form_component({ count: count, date: date }.to_json)}"
    )
  end

  def simulation_cookie
    cookie_string = page.driver.browser.last_response.headers["Set-Cookie"]
    return nil unless cookie_string

    match = cookie_string.match(/investment_simulation_count=([^;]+)/)
    return nil unless match

    JSON.parse(URI.decode_www_form_component(match[1]))
  rescue JSON::ParserError
    nil
  end

  describe "navbar link" do
    context "when anonymous user has not reached limit" do
      it "shows enabled link to investment simulation" do
        visit root_path

        navbar_link = find(".navbar-nav a", text: "Investment Simulation")
        expect(navbar_link[:class]).not_to include("disabled")
        expect(navbar_link["aria-disabled"]).to be_nil
      end
    end

    context "when user is logged in" do
      let(:user) { create(:user) }

      before do
        login_as(user, scope: :user)
      end

      it "shows enabled link regardless of cookie count" do
        set_simulation_cookie(count: 100)
        visit root_path

        navbar_link = find(".navbar-nav a", text: "Investment Simulation")
        expect(navbar_link[:class]).not_to include("disabled")
      end
    end
  end

  describe "investment simulation page" do
    context "when anonymous user has not reached limit" do
      it "shows enabled simulate button" do
        visit investment_simulations_path

        submit_button = find("input[type='submit'], button[type='submit']", match: :first)
        expect(submit_button).not_to be_disabled
      end

      it "shows remaining simulations count" do
        visit investment_simulations_path

        expect(page).to have_text(/\d+ simulation(s)? remaining/i)
      end
    end

    context "when anonymous user has reached limit" do
      before do
        set_simulation_cookie(count: 5)
      end

      it "shows disabled simulate button" do
        visit investment_simulations_path

        submit_button = find(".simulate-btn-wrapper button[type='submit']")
        expect(submit_button).to be_disabled
      end

      it "shows tooltip explaining account requirement" do
        visit investment_simulations_path

        submit_wrapper = find(".simulate-btn-wrapper", match: :first)
        expect(submit_wrapper["title"]).to include("account")
      end

      it "displays sign up prompt" do
        visit investment_simulations_path

        expect(page).to have_text(/sign up|create an account/i)
      end
    end

    context "when user is logged in" do
      let(:user) { create(:user) }

      before do
        login_as(user, scope: :user)
      end

      it "shows enabled simulate button regardless of cookie count" do
        set_simulation_cookie(count: 100)
        visit investment_simulations_path

        submit_button = find("input[type='submit'], button[type='submit']", match: :first)
        expect(submit_button).not_to be_disabled
      end

      it "does not show remaining simulations count" do
        visit investment_simulations_path

        expect(page).to have_no_text(/simulation(s)? remaining/i)
      end
    end
  end

  describe "simulation execution" do
    context "when anonymous user attempts simulation at limit" do
      before do
        set_simulation_cookie(count: 5)
      end

      it "redirects to sign in page with alert" do
        visit investment_simulations_path(
          asset_symbol: stock.symbol,
          amount: 100,
          start_date: 2.months.ago.to_date.to_s
        )

        expect(page).to have_current_path(new_user_session_path)
        expect(page).to have_text(/daily limit/i)
      end
    end

    context "when anonymous user performs simulation under limit" do
      it "increments the simulation count" do
        visit investment_simulations_path(
          asset_symbol: stock.symbol,
          amount: 100,
          start_date: 2.months.ago.to_date.to_s
        )

        cookie_data = simulation_cookie
        expect(cookie_data).to be_present
        expect(cookie_data["count"]).to eq(1)
      end

      it "counts the simulation it has just run in what remains" do
        set_simulation_cookie(count: 3)
        visit investment_simulations_path(asset_symbol: stock.symbol, amount: 100, start_date: 2.months.ago.to_date.to_s)

        expect(page).to have_text("1 simulation remaining")
      end

      it "disables the button after the last simulation of the day" do
        set_simulation_cookie(count: 4)
        visit investment_simulations_path(asset_symbol: stock.symbol, amount: 100, start_date: 2.months.ago.to_date.to_s)

        expect(page).to have_css(".simulate-btn-wrapper button[disabled]")
      end
    end
  end
end
