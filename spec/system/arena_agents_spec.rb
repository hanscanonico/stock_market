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

      expect(page).to have_no_link("Upgrade to Pro")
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

    it "creates one that the user's assistant picks for, and says what to ask it", :aggregate_failures do
      visit new_arena_agent_path
      fill_in I18n.t("arena.agents.form.name"), with: "Nova"
      select I18n.t("arena.picks.name"), from: I18n.t("arena.agents.form.strategy")
      click_button I18n.t("arena.agents.form.submit")

      expect(page).to have_text(I18n.t("arena.agents.flash.created_for_picks"))
      expect(page).to have_text("Pick 5 assets for my Arena agent “Nova” and say why.")
      expect(page).to have_link(I18n.t("arena.picks.waiting.connect"), href: ai_assistants_path)
      expect(page).to have_no_link(I18n.t("arena.agent.backtest"))

      visit arena_agents_path
      expect(page).to have_text(I18n.t("arena.agents.index.not_started.picks"))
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

  describe "running a backtest live" do
    before { driven_by(:rack_test) }

    def run_live(user)
      login_as(user, scope: :user)
      visit arena_backtest_path(create(:arena_backtest, :succeeded, user: user, horizon: "two_weeks").token)
      click_link I18n.t("arena.backtests.show.enter_arena")
      fill_in I18n.t("arena.agents.form.name"), with: "Fortnight Rider"
    end

    it "opens a public agent on the backtest's round length for Pro" do
      run_live(pro)

      expect(page).to have_checked_field(I18n.t("arena.agents.form.public"))
      expect(page).to have_select(I18n.t("arena.agents.form.horizon"), selected: I18n.t("arena.horizons.two_weeks"))
      click_button I18n.t("arena.agents.form.submit")

      expect(pro.arena_agents.sole).to have_attributes(public?: true, horizon: "two_weeks")
    end

    it "opens the private agent a free user will get" do
      run_live(free)

      expect(page).to have_checked_field(I18n.t("arena.agents.form.private"))
      expect(page).to have_no_select(I18n.t("arena.agents.form.horizon"))
      click_button I18n.t("arena.agents.form.submit")

      expect(free.arena_agents.sole).to have_attributes(public?: false, horizon: "continuous")
    end

    it "keeps a free user's form private, whatever a link asks" do
      login_as(free, scope: :user)
      visit new_arena_agent_path(public: "1", horizon: "month")

      expect(page).to have_checked_field(I18n.t("arena.agents.form.private"))
      expect(page).to have_no_select(I18n.t("arena.agents.form.horizon"))
    end

    it "keeps a linked round length through a failed save" do
      login_as(pro, scope: :user)
      visit new_arena_agent_path(public: "1", horizon: "two_months")
      fill_in I18n.t("arena.agents.form.name"), with: " "
      click_button I18n.t("arena.agents.form.submit")

      expect(page).to have_checked_field(I18n.t("arena.agents.form.public"))
      expect(page).to have_select(I18n.t("arena.agents.form.horizon"), selected: I18n.t("arena.horizons.two_months"))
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
      expect(page).to have_text("Live agents: 1")
      find("[aria-label='#{I18n.t('arena.agents.index.emails_turn_off_label', agent: 'Dip Buyer')}']").click

      expect(page).to have_text(I18n.t("arena.agents.flash.emails_off"))
      expect(pro.arena_agents.sole.email_trades).to be(false)
    end

    it "offers Pro to a free user whose one agent is running" do
      free_agent = create(:arena_agent, :private_agent, user: free)
      login_as(free, scope: :user)
      visit arena_agents_path

      expect(page).to have_link(free_agent.name)
      expect(page).to have_css(".gate-notice", text: "Pro has no limit")
      expect(page).to have_link(I18n.t("arena.agents.index.emails_pro"), href: new_subscription_path)
      expect(page).to have_no_link(I18n.t("arena.agents.index.new"))
    end
  end

  describe "the list on a small screen", :js do
    after { clear_emulated_width }

    def buttons_past_the_table
      evaluate_script(<<~JS)
        (() => {
          const table = document.querySelector(".assets-table-container")
          const edge = table.getBoundingClientRect().right
          return [table.scrollWidth - table.clientWidth, [...table.querySelectorAll("button")].filter((button) => button.getBoundingClientRect().right > edge).length]
        })()
      JS
    end

    it "keeps every button of an agent in view, a paused one's too", :aggregate_failures do
      create(:arena_agent, :private_agent, user: pro, name: "MomentumBreakoutTrader_aggressive_v2_MomentumBreakoutTrader")
      create(:arena_agent, :private_agent, user: pro, name: "Dip Buyer", paused_at: 1.day.ago)
      pro.update!(locale: "fr")
      login_as(pro, scope: :user)

      [320, 390, 800, 1000].each do |width|
        emulate_width(width)
        visit arena_agents_path

        expect(page).to have_button("Supprimer", count: 2).and have_button("Choisir celui-ci")
        expect(buttons_past_the_table).to eq([0, 0])
      end
    end

    it "names the switch of the trade emails, whose column has no header there" do
      create(:arena_agent, :private_agent, user: pro)
      login_as(pro, scope: :user)
      emulate_width(390)
      visit arena_agents_path

      expect(page).to have_css("tbody td", text: /Trade emails\s+Turn off/)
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

      expect(page).to have_no_text(I18n.t("arena.agents.form.horizon"))
      choose I18n.t("arena.agents.form.public")
      expect(page).to have_select(I18n.t("arena.agents.form.horizon"), visible: :visible)
    end

    it "keeps the assets chosen for one's own rules while another strategy is looked at", :aggregate_failures do
      create(:stock, symbol: "AAPL", name: "Apple Inc.", asset_values_count: 2)
      visit new_arena_agent_path
      expect(page).to have_no_css("#config_symbols + .ts-wrapper")

      select "Assets I choose", from: "What to trade"
      find_by_id("config_symbols-ts-control").send_keys("AAPL")
      find(".ts-dropdown .option", text: "AAPL (").click
      select "Momentum Rider", from: I18n.t("arena.agents.form.strategy")
      expect(page).to have_no_css("#config_symbols + .ts-wrapper").and have_no_select("What to trade")

      select I18n.t("arena.rulebook.name"), from: I18n.t("arena.agents.form.strategy")
      expect(page).to have_css(".ts-control .item", text: "AAPL (Apple Inc.)")
      fill_in I18n.t("arena.agents.form.name"), with: "Dip buyer"
      click_button I18n.t("arena.agents.form.submit")

      expect(page).to have_css("h1", text: "Dip buyer")
      expect(pro.arena_agents.sole.config).to include("symbols" => ["AAPL"])
    end
  end
end
