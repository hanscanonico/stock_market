# frozen_string_literal: true

# Alpha Arena — public, read-only competition leaderboard and agent detail.
class ArenaController < ApplicationController
  def index
    @leaderboard = Arena::LeaderboardPage.build(params: params.permit(:horizon), viewer: current_user,
                                                ability: current_ability)
  end

  def show
    @agent_page = Arena::AgentPage.build(
      slug: params[:slug], viewer: current_user,
      paginate: ->(scope) { pagy(scope, limit: Arena::AgentPage::DECISIONS_PER_PAGE) }
    )
  rescue ActiveRecord::RecordNotFound
    redirect_to alpha_arena_path
  end
end
