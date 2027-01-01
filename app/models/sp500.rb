# frozen_string_literal: true

# The S&P 500's members, and every change to them since 2008, each company under its ticker of today (ADR 0065).
module Sp500
  FILE = Rails.root.join("config/sp500.yml")
  CONFIG = YAML.load_file(FILE, permitted_classes: [Date]).freeze
  DIGEST = Digest::SHA256.file(FILE).hexdigest.first(12)
  # The first day the file knows the members of.
  KNOWN_FROM = Date.new(2008, 1, 1)
  # Why the one that left did, or why the one that joined came alone.
  REASONS = %w[size bought failed abroad spin_off share_class successor].freeze

  # +date+ is the first session of the change: S&P makes it before the open. +joined_then+ and +left_then+ are the
  # tickers of that day, where the company has another one now. +added_as+ is nil for a company the index chose.
  Change = Data.define(:date, :announced, :joined, :joined_then, :left, :left_then, :why, :added_as, :source) do
    def chosen? = joined.present? && added_as.nil?
  end

  # A spell as a member: +to+ is the first session out, nil for a member still in.
  Span = Data.define(:symbol, :from, :to)

  MEMBERS_ON = CONFIG.fetch("members_on")
  MEMBERS = CONFIG.fetch("members").freeze
  NAMES = CONFIG.fetch("names").freeze

  CHANGES = CONFIG.fetch("changes").map { |change| Change.new(**Change.members.index_with { change[it.to_s] }) }
                  .sort_by { [-it.date.jd, it.joined.to_s, it.left.to_s] }.freeze

  class << self
    # The members at the close of +day+, sorted: the file's, with the changes since undone or those to come made.
    def members_on(day)
      raise ArgumentError, "the S&P 500 is known from #{KNOWN_FROM}" if day < KNOWN_FROM

      held = MEMBERS.to_set
      undone = CHANGES.select { it.date > day && it.date <= MEMBERS_ON }
      made = CHANGES.reverse.select { it.date > MEMBERS_ON && it.date <= day }
      undone.each { |change| held.subtract([change.joined]).merge([change.left].compact) }
      made.each { |change| held.subtract([change.left]).merge([change.joined].compact) }
      held.sort
    end

    def members_at_end_of(year) = members_on(Date.new(year, 12, 31))

    # The companies the index chose since 2008 and that have joined by +today+, newest first.
    def additions(today = Date.current) = CHANGES.select { it.chosen? && it.date <= today }

    # Changes announced and not yet made, soonest first.
    def coming(today = Date.current) = CHANGES.select { it.date > today }.reverse

    def newest_change = CHANGES.first

    # Every Span since KNOWN_FROM.
    def spans
      open = members_on(KNOWN_FROM).index_with(KNOWN_FROM)
      closed = CHANGES.reverse.each_with_object([]) do |change, done|
        done << Span.new(change.left, open.delete(change.left), change.date) if change.left
        open[change.joined] = change.date if change.joined
      end
      closed + open.map { |symbol, from| Span.new(symbol, from, nil) }
    end

    # The change that took +symbol+ out of the index after +day+, if one has.
    def left_after(symbol, day) = CHANGES.rfind { it.left == symbol && it.date > day }

    # The name of a company the app doesn't price; the others have theirs on their asset.
    def name_of(symbol) = NAMES[symbol]
  end
end
