# frozen_string_literal: true

module FedDecisions
  class IndexPage < RateDecisions::IndexPage
    def index_name = "S&P 500"
    def range_width = FedMeetings::RANGE_WIDTH
    def yields? = true

    private

    def decisions = FedMeetings::ALL
    def symbols = { index: "^GSPC", bond_yield: "^TNX" }
  end
end
