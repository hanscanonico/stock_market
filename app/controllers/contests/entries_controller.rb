# frozen_string_literal: true

module Contests
  class EntriesController < LinkController
    # A bot that fills the hidden field is sent back to the page, and nothing is kept.
    def create
      contest = link_contest or return gone
      return redirect_to(contest_board_path(token: token), status: :see_other) if SignupBotTrap.tripped?(params)

      @player = JoinService.call(contest: contest, attributes: picks_params, user: current_user,
                                 consented: analytics_accepted?)
      return redirect_to(contest_player_path(token: @player.token), status: :see_other) if @player.persisted?

      @page = BoardPage.build(contest: contest)
      render "contests/boards/show", status: :unprocessable_content, formats: :html
    end
  end
end
