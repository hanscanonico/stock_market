# frozen_string_literal: true

class HandKeptListsCheckJob < ApplicationJob
  include HealthAlerting

  queue_as :maintenance

  Due = Data.define(:owner, :list, :need, :date, :from, :file) do
    def initialize(owner:, list:, need:, date:, from:, file: "app/models/#{owner.name.underscore}.rb") = super

    def name = [owner.name, list].compact.join("::")
  end

  DECISION_DAYS_TO_ENTER = 2
  MEETINGS_NOTICE_DAYS = 120
  SESSIONS_NOTICE_DAYS = 30
  MEETINGS = [FedMeetings, EcbMeetings].freeze
  TERMS = { CentralBankers => %i[FED ECB], Presidencies => %i[UNITED_STATES FRANCE] }.freeze
  SESSIONS = [NewYorkSession, ParisSession].freeze
  FUNDS_CHECKED_EVERY = 6.months
  OUTLOOKS_PUBLISHED_BY = [12, 15].freeze

  def perform
    today = Date.current
    dues.select { today >= it.from }.each do |due|
      alert("#{due.name} needs #{due.need}", extra: { date: due.date.iso8601, file: due.file })
    end
  end

  private

  def dues
    [*MEETINGS.flat_map { meetings(it) }, *terms, *SESSIONS.map { session(it) }, cac40, funds, outlooks, super_bowl]
  end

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

  # Euronext's reviews take effect on the Monday after a quarter's third Friday.
  def cac40
    checked = Cac40::CHECKED_ON
    fridays = QuarterlyExpiries.dates(checked.year..(checked.year + 1), juneteenth: false)
    review = fridays.map { it.next_occurring(:monday) }.find { it > checked }
    Due.new(Cac40, nil, "its members after Euronext's review", review, review + 1, "config/cac_40.yml")
  end

  def funds
    checked = LargestUsEtfs::CHECKED_ON
    Due.new(LargestUsEtfs, nil, "its funds checked again", checked, checked + FUNDS_CHECKED_EVERY,
            "config/largest_us_etfs.yml")
  end

  def outlooks
    published = Date.new(WallStreetTargets.newest_outlook.year, *OUTLOOKS_PUBLISHED_BY)
    Due.new(WallStreetTargets, nil, "the outlooks for the next year", published, published,
            "config/wall_street_forecasts.yml")
  end

  def super_bowl
    game = SuperBowlWinners::NEXT_GAME
    Due.new(SuperBowlWinners, nil, "the winner and the next game", game, game + 1)
  end
end
