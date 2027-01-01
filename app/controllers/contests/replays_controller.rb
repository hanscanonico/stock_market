# frozen_string_literal: true

module Contests
  # "Play again": the same name and length from the next session, under new links, for whoever asks first.
  class ReplaysController < LinkController
    def create
      contest = link_contest or return gone
      unless BoardPage.build(contest: contest).over?
        return redirect_to(contest_board_path(token: token),
                           status: :see_other)
      end

      again = StartService.call(attributes: { name: contest.name, length: contest.length,
                                              starts_on: Contest.default_first_day&.iso8601 },
                                user: current_user, consented: analytics_accepted?)
      redirect_to contest_organiser_path(token: again.organiser_token), status: :see_other
    end
  end
end
