# frozen_string_literal: true

# The lists typed in by hand that pages read, once one of them has fallen behind the calendar.
class HandKeptListsCheckJob < ApplicationJob
  include HealthAlerting

  queue_as :maintenance

  Due = Data.define(:owner, :list, :need, :date, :from) do
    def name = [owner.name, list].compact.join("::")
    def file = "app/models/#{owner.name.underscore}.rb"
  end

  DECISION_DAYS_TO_ENTER = 2
  MEETINGS_NOTICE_DAYS = 120
  SESSIONS_NOTICE_DAYS = 30
  MEETINGS = [FedMeetings, EcbMeetings].freeze
  TERMS = { CentralBankers => %i[FED ECB], Presidencies => %i[UNITED_STATES FRANCE] }.freeze
  SESSIONS = [NewYorkSession, ParisSession].freeze

  def perform
    today = Date.current
    dues.select { today >= it.from }.each do |due|
      alert("#{due.name} needs #{due.need}", extra: { date: due.date.iso8601, file: due.file })
    end
  end

  private

  def dues = [*MEETINGS.flat_map { meetings(it) }, *terms, *SESSIONS.map { session(it) }, super_bowl]

  def meetings(bank)
    last = bank::ALL.last.date
    unentered = bank::ALL.find { it.rate.nil? }&.date
    [Due.new(bank, nil, "the next calendar", last, last - MEETINGS_NOTICE_DAYS),
     (Due.new(bank, nil, "a decision's rate", unentered, unentered + DECISION_DAYS_TO_ENTER) if unentered)].compact
  end

  def terms
    TERMS.flat_map do |owner, lists|
      lists.map do |list|
        ends = owner.const_get(list).last.to
        Due.new(owner, list, "whoever took office", ends, ends)
      end
    end
  end

  def session(exchange)
    last = exchange::LAST_KNOWN_DAY
    Due.new(exchange, nil, "the next calendar", last, last - SESSIONS_NOTICE_DAYS)
  end

  def super_bowl
    game = SuperBowlWinners::NEXT_GAME
    Due.new(SuperBowlWinners, nil, "the winner and the next game", game, game + 1)
  end
end
