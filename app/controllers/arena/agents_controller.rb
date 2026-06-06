# frozen_string_literal: true

module Arena
  # Pro users manage their own Alpha Arena agents here. The index ("My Agents")
  # is visible to any signed-in user (free users see an upsell); creating is
  # gated to Pro via CanCanCan.
  class AgentsController < ApplicationController
    before_action :authenticate_user!
    before_action :require_agent_creation, only: %i[new create]

    def index
      @page = Arena::MyAgentsPage.build(user: current_user)
    end

    def new
      @form = Arena::AgentForm.build(params: form_params)
    end

    def create
      @agent = Arena::AgentCreationService.call(user: current_user, params: form_params)

      if @agent.persisted?
        notice = @agent.continuous? ? t("arena.agents.flash.created_private") : t("arena.agents.flash.created_public")
        redirect_to alpha_arena_agent_path(@agent), notice: notice
      else
        @form = Arena::AgentForm.build(agent: @agent, params: form_params)
        render :new, status: :unprocessable_content
      end
    end

    def destroy
      agent = current_user.arena_agents.find_by!(slug: params[:id])
      agent.destroy!
      redirect_to arena_agents_path, notice: t("arena.agents.flash.deleted")
    end

    private

    def require_agent_creation
      return if can?(:create, Arena::Agent)

      redirect_to new_subscription_path, alert: t("gates.arena_agent_upgrade")
    end

    def form_params
      params.permit(:name, :strategy_key, :horizon, :public, :frictionless,
                    config: config_keys)
    end

    def config_keys
      Arena::StrategyRegistry::REGISTRY.values.flat_map { |entry| entry.params.keys }.uniq
    end
  end
end
