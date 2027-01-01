# frozen_string_literal: true

module Contests
  class EntriesController < LinkController
    # A bot that fills the hidden field is sent back to the page, and nothing is kept. The link itself is proof enough
    # of a person, so the form has no time to wait.
    def create
      contest = link_contest or return gone
      return back_to_board if params[SignupBotTrap::HONEYPOT_PARAM].present?

      @player = JoinService.call(contest: contest, attributes: picks_params, consented: analytics_consented?)
      return redirect_to(contest_player_path(token: @player.token), status: :see_other) if @player.persisted?
      return back_to_board(alert: @player.errors.full_messages_for(:base).to_sentence) if @player.errors[:base].any?

      @page = BoardPage.build(contest: contest)
      render "contests/boards/show", status: :unprocessable_content, formats: :html
    end

    private

    # Once picks have closed or the contest is full, the page has no form left to show the reason beside.
    def back_to_board(alert: nil) = redirect_to(contest_board_path(token: token), alert: alert, status: :see_other)
  end
end
