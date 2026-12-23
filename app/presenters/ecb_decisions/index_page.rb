# frozen_string_literal: true

module EcbDecisions
  class IndexPage < RateDecisions::IndexPage
    def index_name = "CAC 40"
    def range_width = nil
    def yields? = false

    private

    def decisions = EcbMeetings::ALL
    def symbols = { index: "^FCHI" }
  end
end
