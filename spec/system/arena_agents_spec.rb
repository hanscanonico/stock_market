# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — user agents" do
  let(:pro) { create(:user, :pro) }
  let(:free) { create(:user) }

  describe "the create entry point" do
    it "invites guests to test a strategy, without a Pro prompt" do
      driven_by(:rack_test)
      visit alpha_arena_path

      expect(page).to have_link(I18n.t("arena.cta.try"), href: new_arena_backtest_path)
      expect(page).to have_no_link(I18n.t("gates.signup_link"))
      expect(page).to have_no_css(".gate-notice")
      expect(page).to have_no_link(I18n.t("arena.cta.button"))
    end

    it "offers a free user their first agent, without a Pro prompt" do
      driven_by(:rack_test)
      login_as(free, scope: :user)
      visit alpha_arena_path

      expect(page).to have_no_link(I18n.t("gates.upgrade_link"))
      expect(page).to have_no_css(".gate-notice")
      expect(page).to have_link(I18n.t("arena.cta.button"), href: new_arena_agent_path)
    end

    it "keeps the My agents link for a free user whose one agent is running" do
      driven_by(:rack_test)
      create(:arena_agent, :private_agent, user: free)
      login_as(free, scope: :user)
      visit alpha_arena_path

      expect(page).to have_link(I18n.t("arena.cta.my_agents"), href: arena_agents_path)
      expect(page).to have_no_link(I18n.t("arena.cta.button"))
    end

    it "shows the create button to pro users" do
      driven_by(:rack_test)
      login_as(pro, scope: :user)
      visit alpha_arena_path

      expect(page).to have_link(I18n.t("arena.cta.button"), href: new_arena_agent_path)
    end
  end

  describe "creating a private agent" do
    before do
      driven_by(:rack_test)
      login_as(pro, scope: :user)
    end

    it "creates an owner-only continuous agent that stays off the leaderboard" do
      visit new_arena_agent_path
      fill_in I18n.t("arena.agents.form.name"), with: "My Reverter"
      click_button I18n.t("arena.agents.form.submit")

      agent = pro.arena_agents.sole
      expect(agent).to have_attributes(public?: false, horizon: "continuous")

      visit arena_agents_path
      expect(page).to have_link("My Reverter")
      expect(page).to have_text(I18n.t("arena.agents.index.visibility_private"))

      visit alpha_arena_path
      expect(page).to have_no_text("My Reverter")
    end

    it "hides a private agent's detail page from other users" do
      agent = create(:arena_agent, :private_agent, user: pro, name: "Secret Bot")
      logout(:user)
      login_as(create(:user), scope: :user)

      visit alpha_arena_agent_path(agent.slug)

      expect(page).to have_current_path(alpha_arena_path)
      expect(page).to have_no_text("Secret Bot")
    end
  end

  describe "creating a public agent" do
    before do
      driven_by(:rack_test)
      login_as(pro, scope: :user)
    end

    it "lists the agent on the matching leaderboard horizon" do
      visit new_arena_agent_path
      fill_in I18n.t("arena.agents.form.name"), with: "Public Rider"
      choose I18n.t("arena.agents.form.public")
      # The (hidden, enabled) horizon select submits its default "week" without JS.
      click_button I18n.t("arena.agents.form.submit")

      agent = pro.arena_agents.sole
      expect(agent).to have_attributes(public?: true, horizon: "week")

      visit alpha_arena_path(horizon: "week")
      expect(page).to have_link("Public Rider")
    end
  end

  it "keeps the public leaderboard for Pro" do
    driven_by(:rack_test)
    login_as(free, scope: :user)
    visit new_arena_agent_path

    expect(page).to have_field(I18n.t("arena.agents.form.public"), disabled: true)
    expect(page).to have_link(I18n.t("gates.badge_pro"), href: new_subscription_path)
  end

  describe "deleting and limits" do
    before do
      driven_by(:rack_test)
      login_as(pro, scope: :user)
    end

    it "deletes an owned agent" do
      create(:arena_agent, :private_agent, user: pro, name: "Doomed")

      visit arena_agents_path
      click_button I18n.t("arena.agents.index.delete")

      expect(Arena::Agent.exists?(name: "Doomed")).to be false
    end

    it "says how many agents run, and switches one's trade emails off" do
      create(:arena_agent, :private_agent, user: pro, name: "Dip Buyer")

      visit arena_agents_path
      expect(page).to have_text("Live agents: 1 of 10")
      find("[aria-label='#{I18n.t('arena.agents.index.emails_turn_off_label', agent: 'Dip Buyer')}']").click

      expect(page).to have_text(I18n.t("arena.agents.flash.emails_off"))
      expect(pro.arena_agents.sole.email_trades).to be(false)
    end

    it "offers Pro to a free user whose one agent is running" do
      free_agent = create(:arena_agent, :private_agent, user: free)
      login_as(free, scope: :user)
      visit arena_agents_path

      expect(page).to have_link(free_agent.name)
      expect(page).to have_css(".gate-notice", text: "Pro runs 10")
      expect(page).to have_link(I18n.t("arena.agents.index.emails_pro"), href: new_subscription_path)
      expect(page).to have_no_link(I18n.t("arena.agents.index.new"))
    end
  end

  describe "the strategy form", :js do
    before do
      login_as(pro, scope: :user)
      accept_cookie_consent
    end

    it "toggles param inputs by strategy and reveals the horizon for public agents" do
      visit new_arena_agent_path
      select "Mean Reverter", from: I18n.t("arena.agents.form.strategy")
      expect(page).to have_field(I18n.t("arena.agents.form.param_labels.max_rsi"))
      expect(page).to have_no_field(I18n.t("arena.agents.form.param_labels.lookback"), visible: :visible)

      select "Momentum Rider", from: I18n.t("arena.agents.form.strategy")
      expect(page).to have_field(I18n.t("arena.agents.form.param_labels.lookback"))
      expect(page).to have_no_field(I18n.t("arena.agents.form.param_labels.max_rsi"), visible: :visible)

      expect(page).to have_no_select(I18n.t("arena.agents.form.horizon"), visible: :visible)
      choose I18n.t("arena.agents.form.public")
      expect(page).to have_select(I18n.t("arena.agents.form.horizon"), visible: :visible)
    end
  end
end
