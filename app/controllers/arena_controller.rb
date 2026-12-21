# frozen_string_literal: true

class ArenaController < ApplicationController
  def index
    @leaderboard = Arena::LeaderboardPage.build(
      params: params.permit(:horizon), viewer: current_user, ability: current_ability
    )
  end

  def show
    @agent_page = Arena::AgentPage.build(
      slug: params[:slug], viewer: current_user, ability: current_ability,
      paginate: ->(scope, **options) { pagy(scope, **options) }
    )
  rescue ActiveRecord::RecordNotFound
    redirect_to alpha_arena_path
  end
end
