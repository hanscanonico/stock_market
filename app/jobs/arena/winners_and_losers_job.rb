# frozen_string_literal: true

module Arena
  # Works out what Claude's page shows of its sales after each daily run, so that no visitor waits for it
  # (docs/adr/0064-winners-and-losers.md).
  class WinnersAndLosersJob < ApplicationJob
    queue_as :maintenance

    def perform = WinnersAndLosersService.refresh
  end
end
