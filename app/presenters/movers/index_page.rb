# frozen_string_literal: true

module Movers
  class IndexPage
    List = Data.define(:key, :movers, :total) do
      def cut_short? = total > movers.size
    end

    def self.build
      new
    end

    delegate :session_date, to: :result

    def today = @today ||= LiveQuotes::TodaysMovers.new(last_session: session_date)

    def lists
      result.rankings.map { |key, ranking| List.new(key: key, movers: ranking.movers, total: ranking.total) }
    end

    private

    def result
      @result ||= Assets::MoversService.call
    end
  end
end
