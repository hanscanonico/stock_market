# frozen_string_literal: true

module Contests
  # The link everyone gets: join before the start, the ranking after it.
  class BoardsController < LinkController
    def show
      return gone unless link_contest

      @page = BoardPage.build(contest: link_contest)
      @player = ContestPlayer.new(contest: link_contest)
    end
  end
end
