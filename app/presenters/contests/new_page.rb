# frozen_string_literal: true

module Contests
  # The page that explains a contest between friends, with the form that starts one.
  class NewPage
    def self.build(contest:, now: Time.current) = new(contest: contest, now: now)

    def initialize(contest:, now:)
      @contest = contest
      @now = now
    end

    attr_reader :contest

    def first_days = @first_days ||= Contest.first_days(@now)
    def chosen_first_day = contest.starts_on || Contest.default_first_day(@now)
    def chosen_length = contest.length || "three_months"

    # The chance, in %, that five stocks drawn at random beat the S&P 500 over a year, and that one of eight does.
    def alone = BoardPage::LUCK.fetch("year").first
    def one_of_eight = BoardPage::LUCK.fetch("year")[7]
    def luck_since = BoardPage::LUCK.fetch("since")
  end
end
