# frozen_string_literal: true

module FollowsIndexes
  include QuoteRequests

  private

  def follow(indexes)
    @now = LiveQuotes::IndexesNow.new(indexes.map(&:symbol))
    ask_as_the_page_opens { ask_for_list(@now) }
  end
end
