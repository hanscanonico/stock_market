# frozen_string_literal: true

module Contests
  # What the organiser can do to a player: give another nickname, or remove them.
  class OrganisedPlayersController < LinkController
    before_action :require_player

    def update
      if @player.update(params.expect(contest_player: [:nickname]))
        return redirect_to(contest_organiser_path(token: token), notice: t("contests.organiser.player_renamed"),
                                                                 status: :see_other)
      end

      @page = BoardPage.build(contest: @contest)
      render "contests/organisers/show", status: :unprocessable_content, formats: :html
    end

    def destroy
      @player.destroy!
      redirect_to contest_organiser_path(token: token), notice: t("contests.organiser.removed"), status: :see_other
    end

    private

    def link_contest = @link_contest ||= Contest.from_organiser_token(token)

    def require_player
      @contest = link_contest or return gone

      @player = @contest.players.find(params.expect(:id))
    end
  end
end
