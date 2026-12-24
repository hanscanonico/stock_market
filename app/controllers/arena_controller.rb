# frozen_string_literal: true

class ArenaController < ApplicationController
  include QuoteRequests

  def index
    @leaderboard = Arena::LeaderboardPage.build(
      params: params.permit(:horizon), viewer: current_user, ability: current_ability
    )
    ask_as_the_page_opens { ask_for_list(@leaderboard.live) }
  end

  def show
    @agent_page = Arena::AgentPage.build(
      slug: params[:slug], viewer: current_user, paginate: method(:pagy), at_current_prices: true
    )
    ask_as_the_page_opens { ask_for_list(@agent_page.live) }
  rescue ActiveRecord::RecordNotFound
    redirect_to alpha_arena_path
  end
end
