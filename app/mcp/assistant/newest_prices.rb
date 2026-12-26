# frozen_string_literal: true

module Assistant
  # The newest prices of some assets. No page will ask again after an answer, so a quote on its way is worth a wait.
  class NewestPrices
    LONGEST_WAIT = 2.5.seconds
    PAUSE = 0.1.seconds

    def self.of(assets) = new(assets).prices

    def initialize(assets)
      @assets = assets
    end

    def prices
      LiveQuotes::Board.ask_for(list.stale_symbols) if LiveQuotes::Board.enabled?
      wait while awaited?
      list.prices
    end

    private

    def list = @list ||= LiveQuotes::PriceList.new(@assets, extended_hours: false)

    def awaited? = clock < deadline && LiveQuotes::Board.expected?(*list.stale_symbols)

    def wait
      sleep PAUSE
      @list = nil
    end

    def deadline = @deadline ||= clock + LONGEST_WAIT
    def clock = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end
