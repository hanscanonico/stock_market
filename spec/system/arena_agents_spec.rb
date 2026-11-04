# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — user agents", type: :system do
  let(:pro) { create(:user, :pro) }
  let(:free) { create(:user) }

  describe "the create entry point" do
    it "keeps the Pro prompt off the Arena page for guests" do
      driven_by(:rack_test)
      visit alpha_arena_path

      expect(page).to have_no_link(I18n.t("gates.signup_link"))
      expect(page).to have_no_css(".gate-notice")
      expect(page).to have_no_link(I18n.t("arena.cta.button"))
    end

    it "keeps the Pro prompt off the Arena page for free users" do
      driven_by(:rack_test)
      login_as(free, scope: :user)
      visit alpha_arena_path

      expect(page).to have_no_link(I18n.t("gates.upgrade_link"))
      expect(page).to have_no_css(".gate-notice")
      expect(page).to have_no_link(I18n.t("arena.cta.button"))
      expect(page).to have_no_link(I18n.t("arena.cta.my_agents"))
    end

    it "keeps the My agents link for a free user who still owns an agent" do
      driven_by(:rack_test)
      create(:arena_agent, user: free)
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
      expect(page).to have_no_content("My Reverter")
    end

    it "hides a private agent's detail page from other users" do
      agent = create(:arena_agent, :private_agent, user: pro, name: "Secret Bot")
      logout(:user)
      login_as(create(:user), scope: :user)

      visit alpha_arena_agent_path(agent.slug)

      expect(page).to have_current_path(alpha_arena_path)
      expect(page).to have_no_content("Secret Bot")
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
      # The (hidden, enabled) horizon select submits its default "day" without JS.
      click_button I18n.t("arena.agents.form.submit")

      agent = pro.arena_agents.sole
      expect(agent).to have_attributes(public?: true, horizon: "day")

      visit alpha_arena_path
      expect(page).to have_link("Public Rider")
    end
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

    it "blocks creating past the per-user limit" do
      create_list(:arena_agent, Arena::Agent::AGENT_LIMIT, :private_agent, user: pro)

      visit new_arena_agent_path
      fill_in I18n.t("arena.agents.form.name"), with: "One Too Many"
      click_button I18n.t("arena.agents.form.submit")

      expect(page).to have_text("at most")
      expect(pro.arena_agents.count).to eq(Arena::Agent::AGENT_LIMIT)
    end
  end

  describe "the strategy form", :js do
    before do
      login_as(pro, scope: :user)
      visit root_path
      # Dismiss the cookie consent overlay so it doesn't intercept clicks
      page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
    end

    it "toggles param inputs by strategy and reveals the horizon for public agents" do
      visit new_arena_agent_path

      # Default strategy (Mean Reverter / oversold_rsi) shows its RSI param
      expect(page).to have_field(I18n.t("arena.agents.form.param_labels.max_rsi"))
      expect(page).to have_no_field(I18n.t("arena.agents.form.param_labels.lookback"), visible: true)

      select "Momentum Rider", from: I18n.t("arena.agents.form.strategy")
      expect(page).to have_field(I18n.t("arena.agents.form.param_labels.lookback"))
      expect(page).to have_no_field(I18n.t("arena.agents.form.param_labels.max_rsi"), visible: true)

      expect(page).to have_no_select(I18n.t("arena.agents.form.horizon"), visible: true)
      choose I18n.t("arena.agents.form.public")
      expect(page).to have_select(I18n.t("arena.agents.form.horizon"), visible: true)
    end
  end
end
