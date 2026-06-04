# frozen_string_literal: true

# Alpha Arena — public, read-only competition leaderboard.
class ArenaController < ApplicationController
  def index
    @leaderboard = Arena::LeaderboardPage.build(params: params.permit(:horizon))
  end
end
