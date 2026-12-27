# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Pro trial offers" do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:offer) { "Try Pro free for 7 days" }

  before do
    travel_to(Time.zone.local(2026, 12, 27, 15))
    create(:arena_agent, :private_agent, user: user)
    sign_in user
  end

  def gate = response.parsed_body.at_css(".gate-notice")
  def plan_card = response.parsed_body.at_css(".pricing-plan-pro")
  def trial_form = gate&.at_css("form[action='#{pro_trial_path}']")

  it "sits at a free limit beside the upgrade link, coming back to the page", :aggregate_failures do
    get arena_agents_path

    expect(trial_form.at_css("button").text).to eq(offer)
    expect(trial_form.at_css("input[name=return_to]")["value"]).to eq(arena_agents_path)
    expect(trial_form["data-turbo-frame"]).to eq("_top")
    expect(gate.at_css("a[href='#{new_subscription_path}']").text).to start_with("Upgrade to Pro")
  end

  it "is also offered under the limit of saved screens' emails" do
    get saved_screeners_path
    expect(trial_form).to be_present
  end

  it "is offered beside the price of Pro" do
    get new_subscription_path
    expect(plan_card.at_css("form[action='#{pro_trial_path}'] button").text).to eq(offer)
  end

  context "with the trial running" do
    before { user.update!(pro_trial_ends_at: 3.days.from_now) }

    it "shows no gate where the trial gives the right", :aggregate_failures do
      [arena_agents_path, saved_screeners_path].each do |path|
        get path
        expect(response.parsed_body.at_css("main h1")).to be_present
        expect(gate).to be_nil
      end
    end

    it "names its end date in the account menu and on the account page", :aggregate_failures do
      get edit_user_registration_path

      body = response.parsed_body
      expect(body.at_css(".navbar-dropdown-menu").text.squish).to include("Pro trial until December 30, 2026")
      expect(body.at_css("main").text.squish).to include("Your free Pro trial runs until December 30, 2026.")
      expect(body.at_css(".navbar-dropdown-menu a[href='#{new_subscription_path}']")).to be_present
    end

    it "names its end date beside the price of Pro, which can still be bought", :aggregate_failures do
      get new_subscription_path

      expect(plan_card.text).to include("Pro trial until December 30, 2026")
      expect(plan_card.css("form").pluck("action")).to eq([subscription_path])
    end
  end

  context "with the trial over" do
    before { user.update!(pro_trial_ends_at: 1.day.ago) }

    it "shows the gate again, without the offer", :aggregate_failures do
      get arena_agents_path

      expect(gate.text).to include("Upgrade to Pro")
      expect(trial_form).to be_nil
    end

    it "says nothing of it on the account page" do
      get edit_user_registration_path
      body = response.parsed_body
      expect([body.at_css("main"), body.at_css(".navbar-dropdown-menu")].map(&:text).join).not_to include("trial")
    end
  end

  context "with a former subscriber" do
    before { user.update!(subscription_status: "canceled") }

    it "keeps the upgrade link only" do
      get arena_agents_path
      expect(trial_form).to be_nil
    end
  end
end
