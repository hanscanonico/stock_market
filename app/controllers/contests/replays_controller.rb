# frozen_string_literal: true

module Contests
  # "Play again": the same name and length from the next session, under new links. The first to ask gets the organiser's
  # link; everyone after, under the same lock, the new contest's link to join.
  class ReplaysController < LinkController
    def create
      contest = link_contest or return gone
      return redirect_to(contest_board_path(token: token), status: :see_other) unless BoardPage.build(contest:).over?

      contest.with_lock do
        again = contest.next_contest
        next redirect_to(contest_board_path(token: again.join_token), status: :see_other) if again

        again = StartService.call(attributes: { name: contest.name, length: contest.length,
                                                starts_on: Contest.default_first_day&.iso8601 },
                                  consented: analytics_consented?)
        contest.update!(next_contest: again)
        redirect_to contest_organiser_path(token: again.organiser_token), status: :see_other
      end
    end
  end
end
