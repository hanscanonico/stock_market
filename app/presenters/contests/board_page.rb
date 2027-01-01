# frozen_string_literal: true

module Contests
  # What everyone with the link reads: who has joined, then, once New York has opened on the first day, every pick and
  # the ranking (docs/adr/0069-contests-between-friends.md).
  class BoardPage
    LUCK = YAML.load_file(Rails.root.join("config/contest_luck.yml")).freeze
    PLAYER_COLORS = [*StockPicksRaces::ShowPage::LIST_COLORS, "#549054", "#C27A12", "#3572C6"].freeze
    # The best players' lines are drawn at first; the others wait in the legend.
    DRAWN = 5
    HOUSE_LINES = {
      "sp500" => { borderColor: Charts::OptionsBuilderService::INK_MUTED,
                   **Charts::OptionsBuilderService::REFERENCE_LINE },
      "monkey" => { borderColor: Arena::LineChart::STRATEGY_COLORS["random_monkey"], borderDash: [5, 3] },
      "claude" => { borderColor: Arena::LineChart::STRATEGY_COLORS[Lineup::CLAUDE], borderDash: [2, 3] }
    }.freeze

    Row = Data.define(:place, :line, :result) do
      delegate :change, to: :result
      delegate :name, :kind, :house?, to: :line
    end

    def self.build(contest:, now: Time.current) = new(contest: contest, now: now)

    def initialize(contest:, now:)
      @contest = contest
      @now = now
    end

    attr_reader :contest

    delegate :name, :starts_on, :ends_on, :length, to: :contest

    def locked? = contest.locked?(@now)
    def players = @players ||= contest.players.to_a
    def full? = players.size >= Contest::MAX_PLAYERS
    def lineup = @lineup ||= Lineup.new(contest, players: players)

    def results
      return unless locked?

      @results ||= ResultsService.call(starts_on: starts_on, last_day: ends_on, index_id: lineup.index_id,
                                       lines: lineup.lines.to_h { [it.key, it.asset_ids] })
    end

    def as_of = results&.as_of
    def begun? = as_of.present?
    def finished? = begun? && as_of >= ends_on
    def over? = finished? || (locked? && players.none?)

    # The house lines wait for the first close and the Arena's turn at it; one whose draw left nothing sits out.
    def waiting_house = %i[monkey claude].select { contest.public_send(:"#{it}_asset_ids").nil? }
    def sitting_out = %i[monkey claude].select { contest.public_send(:"#{it}_asset_ids") == [] }

    # Lines to show: the players', and each house line with something to hold.
    def lines = lineup.lines.select { it.asset_ids.any? }

    # Best first; a line still without a price waits at the end. Lines level at the shown figure share a place.
    def ranking
      return [] unless begun?

      @ranking ||= begin
        rows = lines.map { [it, results.line(it.key)] }.sort_by.with_index { |(_, result), i| [best_first(result), i] }
        shown = rows.filter_map { |_, result| result.change&.round(1) }
        rows.map { |line, result| Row.new(place: place(result.change, shown), line: line, result: result) }
      end
    end

    def sp500 = ranking.find { it.kind == :sp500 }
    def player_count = players.size

    # [key, values] of the sentence about luck, which the ranking's own figures make true.
    def luck
      return unless begun? && player_count.positive? && sp500&.change

      share = LUCK.fetch(length)[player_count.clamp(1, Contest::MAX_PLAYERS) - 1]
      key = luck_key
      [key, { count: player_count, length: length, since: LUCK.fetch("since"),
              share: key == :nobody ? (100 - share).round(1) : share }]
    end

    def chart
      return unless begun? && results.days.size > 1

      { data: { labels: results.days.map(&:to_s), datasets: datasets }, options: { scales: { y: { ticks: {
        format: Charts::NumberFormat::CHANGE
      } } } } }
    end

    # { asset id => Asset } of every line's holdings.
    def assets = @assets ||= Asset.where(id: lineup.asset_ids).index_by(&:id)

    def holdings(row) = row.result.holdings.sort_by { [best_first(it), it.asset_id] }
    def stopped?(holding) = holding.counted_on && holding.counted_on < as_of - ResultsService::STOPPED_AFTER

    private

    def best_first(result) = -(result.change || -Float::INFINITY)
    def place(change, shown) = change && (1 + shown.count { it > change.round(1) })

    def luck_key
      return :alone if player_count == 1

      bar = sp500.change.round(1)
      ranking.any? { it.kind == :player && it.change && it.change.round(1) > bar } ? :someone : :nobody
    end

    def datasets
      players = ranking.select { it.kind == :player }
      drawn = players.first(DRAWN).map(&:line)
      player_sets = players.each_with_index.map do |row, i|
        dataset(row, borderColor: PLAYER_COLORS[i % PLAYER_COLORS.size], hidden: drawn.exclude?(row.line))
      end
      house_sets = ranking.select(&:house?).map { dataset(it, **HOUSE_LINES.fetch(it.line.key)) }
      [*player_sets, *house_sets].reject { it[:data].empty? }
    end

    def dataset(row, **style)
      { label: row.name, name: row.name, data: row.result.points.map { it.round(2) }, spanGaps: true, **style }
    end
  end
end
