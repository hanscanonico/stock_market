# frozen_string_literal: true

module Assistant
  # The newest prices of some assets. No page will ask again after an answer, so a quote on its way is worth a wait.
  class NewestPrices
    # It holds one of the few threads that serve the site.
    LONGEST_WAIT = 2.5.seconds
    # The worker looks for a job every half second (config/queue.yml).
    PAUSE = 0.25.seconds

    def self.of(assets, wait: true) = new(assets).prices(wait: wait)

    def initialize(assets)
      @assets = assets
    end

    def prices(wait:)
      list = newest
      return list.prices unless LiveQuotes::Board.enabled?

      stale = list.stale_symbols
      LiveQuotes::Board.ask_for(stale)
      return list.prices unless wait && LiveQuotes::Board.on_its_way?(stale)

      wait_for(stale)
      newest.prices
    end

    private

    def newest = LiveQuotes::PriceList.new(@assets, extended_hours: false)

    def wait_for(symbols)
      deadline = clock + LONGEST_WAIT
      sleep PAUSE while clock < deadline && LiveQuotes::Board.on_its_way?(symbols)
    end

    def clock = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end
