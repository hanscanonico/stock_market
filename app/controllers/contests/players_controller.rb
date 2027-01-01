# frozen_string_literal: true

module Contests
  # A player's own link: their five, which they change until the start, and the way out.
  class PlayersController < LinkController
    before_action :require_player

    def show; end

    def update
      return render(:show, status: :unprocessable_content, formats: :html) unless @player.update(picks_params)

      redirect_to contest_player_path(token: token), notice: t("contests.player.changed"), status: :see_other
    end

    def destroy
      @player.destroy!
      redirect_to contest_board_path(token: @player.contest.join_token), notice: t("contests.player.left"),
                                                                         status: :see_other
    end

    private

    def link_contest = player&.contest
    def player = @player ||= ContestPlayer.from_token(token)

    def require_player
      player or return gone

      @page = BoardPage.build(contest: @player.contest)
    end
  end
end
