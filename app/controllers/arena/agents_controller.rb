# frozen_string_literal: true

module Arena
  class AgentsController < ApplicationController
    include QuoteRequests

    before_action :authenticate_user!
    before_action :require_agent_creation, only: %i[new create]
    before_action :find_agent, only: %i[update resume destroy]

    def index
      @page = Arena::MyAgentsPage.build(user: current_user)
      ask_as_the_page_opens { ask_for_list(@page.live) }
    end

    def new
      @form = agent_form
    end

    def create
      @agent = Arena::AgentCreationService.call(user: current_user, params: form_params)

      if @agent.persisted?
        redirect_to alpha_arena_agent_path(@agent), notice: t("arena.agents.flash.#{creation_of(@agent)}")
      else
        @form = agent_form(@agent)
        render :new, status: :unprocessable_content, formats: :html
      end
    end

    def update
      wanted = ActiveModel::Type::Boolean.new.cast(params.expect(agent: [:email_trades])[:email_trades]) || false
      @agent.update_columns(email_trades: wanted) # an old config the registry no longer accepts must not block this
      redirect_to arena_agents_path, notice: t("arena.agents.flash.#{wanted ? 'emails_on' : 'emails_off'}")
    end

    def resume
      Arena::KeepToPlanService.call(current_user, chosen: @agent)
      redirect_back_or_to arena_agents_path, notice: t("arena.agents.flash.resumed", agent: @agent.name)
    end

    def destroy
      @agent.destroy!
      Arena::KeepToPlanService.call(current_user) # a paused agent takes its place
      redirect_to arena_agents_path, notice: t("arena.agents.flash.deleted")
    end

    private

    def find_agent
      @agent = current_user.arena_agents.find_by!(slug: params.expect(:id))
    end

    def creation_of(agent)
      return "created_for_picks" if agent.takes_picks?

      agent.continuous? ? "created_private" : "created_public"
    end

    def require_agent_creation
      return if can?(:create, Arena::Agent)

      limit = Entitlement.arena_agent_limit(current_user)
      return redirect_to new_subscription_path, alert: t("gates.arena_agent_limit", count: limit) if limit

      redirect_to arena_agents_path, alert: full_account_message
    end

    def full_account_message
      most = Entitlement.arena_agent_cap(current_user)
      Arena::Agent.new.errors.generate_message(:base, :agent_limit_reached, count: most)
    end

    def agent_form(agent = nil)
      Arena::AgentForm.build(agent: agent, params: form_params.with_defaults(name: tested_name),
                             can_publish: can?(:publish, Arena::Agent))
    end

    # Read here, as analytics keep the addresses of pages: the name of a test is for its owner alone.
    def tested_name
      current_user.arena_backtests.where(token: params.permit(:from)[:from]).pick(:name)
    end

    def form_params
      params.permit(:name, :template, :strategy_key, :horizon, :public, :frictionless,
                    config: Arena::StrategyRegistry.permitted_config)
    end
  end
end
