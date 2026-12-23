# frozen_string_literal: true

module FedDecisions
  class IndexPage
    KINDS = %i[raised held cut].freeze

    Meeting = Data.define(:decision, :moves) do
      delegate :date, :kind, to: :decision
      delegate :day, :after, :yield_change, to: :moves
    end

    # What followed one kind of decision, or any session at all.
    Group = Data.define(:kind, :day, :after)

    delegate :last_date, :any_day, to: :result, allow_nil: true

    def self.build = new

    def meetings
      @meetings ||= FedMeetings::ALL.filter_map do |decision|
        moves = result&.rows&.fetch(decision.date, nil)
        Meeting.new(decision: decision, moves: moves) if moves
      end
    end

    # Newest first, by year.
    def years = meetings.reverse.group_by { |meeting| meeting.date.year }
    def first_year = meetings.first.date.year
    def record = summary(meetings, :day)

    def groups
      by_kind = meetings.group_by(&:kind)
      KINDS.filter_map { |kind| group(kind, by_kind[kind]) if by_kind[kind] } +
        [Group.new(kind: :any, day: result.any_day, after: result.any_after)]
    end

    def upcoming = FedMeetings::ALL.map(&:date).select { |date| date > last_date }

    private

    def group(kind, held) = Group.new(kind: kind, day: summary(held, :day), after: summary(held, :after))
    def summary(held, window) = ChangeSummary.of(held.filter_map(&window))

    def result
      return @result if defined?(@result)

      @result = Assets::DecisionDaysService.call(dates: FedMeetings::ALL.map(&:date))
    end
  end
end
