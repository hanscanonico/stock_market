# frozen_string_literal: true

module StockPicksRaces
  class ShowPage
    CLAUDE_HORIZON = "year"
    # A year round may open on the year's first session, as late as January 4; one opened later ran a shorter race.
    FIRST_WEEK = 6
    # Apart from each other and from Claude's for colour-blind readers, in both themes (ADR 0060); the dash tells a
    # list from a rule of the same colour.
    LIST_COLORS = %w[#001854 #540C00 #3C6000 #0C3CA8 #9C5484].freeze
    RULE_COLORS = %w[#549054 #9C5484 #0C3CA8 #3C6000 #540C00 #001854].freeze
    RULE_LINE = { borderDash: [5, 3], borderWidth: 1.5 }.freeze
    CLAUDE_LINE = { borderDash: [2, 3] }.freeze
    ORDER = %i[list dogs best_members worst_members best_sector worst_sector sixty_forty claude index].freeze

    # One of Claude's year-long agents, in its round of the race's year: it trades, and pays costs.
    ClaudeLine = Data.define(:key, :agent, :change, :valued_on, :points) do
      def kind = :claude
      def list = nil
      def holdings = []
      def late = []
      def waiting = []
      def best_first = []
    end

    Row = Data.define(:place, :line, :gap, :beaten_share) do
      delegate :change, :kind, to: :line
    end

    def self.build(year: StockPicksRaces.current_year) = new(year: year)

    def initialize(year:)
      @year = year
    end

    attr_reader :year

    def race = @race ||= RaceService.call(year: year, session: session)
    def last_date = session.date
    def begun? = race&.begun? || false
    def as_of = race&.as_of
    def finished? = race&.finished || false
    def sessions = race.days.size
    def first_session = (Date.new(year, 1, 1)..).find { NewYorkSession.trading_day?(it) }
    def lists = StockPicksRaces.lists_of(year)
    def other_years = StockPicksRaces.years - [year]
    def draws = race&.draws
    def forecast = race&.forecast

    # Every line in the order of the page's list: published lists first, the S&P 500 last.
    def lines
      return [] unless race

      @lines ||= (race.lines + claude_lines).sort_by.with_index { |line, i| [ORDER.index(line.kind), i] }
    end

    def sp500 = lines.find { it.kind == :index }

    # Best first; a line still without a price waits at the end.
    def ranking
      return [] unless begun?

      @ranking ||= lines.sort_by.with_index { |line, i| [-(line.change || -Float::INFINITY), i] }
                        .each_with_index.map { |line, i| row(line, i + 1) }
    end

    # The published lists and the S&P 500, best first, for the sentence that opens the page.
    def headline = ranking.select { %i[list index].include?(it.kind) && it.change }
    def leader = headline.find { it.kind == :list }

    def provisional? = race&.provisional || false
    def ranked_on = race&.ranked_on

    def claude? = lines.any? { it.kind == :claude }
    def claude_valued_on = lines.filter_map { it.valued_on if it.kind == :claude }.max

    # Why the rules' stocks may still change, or when they were picked; nil once the race has begun and they're settled.
    def ranked_note
      return unless ranked_on
      return [:provisional, { previous: year - 1, date: ranked_on }] if provisional?

      [:ranked_on, { date: ranked_on }] unless begun?
    end

    def chart
      return unless begun? && race.days.size > 1

      { data: { labels: race.days.map(&:to_s), datasets: datasets }, options: { scales: { y: { ticks: {
        format: Charts::NumberFormat::CHANGE
      } } } } }
    end

    def line_name(line)
      model = Arena::StrategyRegistry.label_for(line.key) if line.kind == :claude
      I18n.t("stock_picks_races.lines.#{line.kind}", list: line.list && list_name(line.list), year: year - 1,
                                                     symbol: line.holdings.first&.symbol, model: model)
    end

    def list_name(list)
      return I18n.t("stock_picks_races.ai_list", ai: list.chosen_by, publisher: list.publisher) if list.chosen_by

      list.publisher
    end

    def name_of(symbol) = assets[symbol]&.processed_name || symbol
    def listed?(symbol) = assets.key?(symbol)

    private

    def row(line, place)
      return Row.new(place: place, line: line, gap: nil, beaten_share: nil) unless line.change

      Row.new(place: place, line: line, gap: (line.change - sp500.change if sp500&.change),
              beaten_share: draws&.beaten_share(line.change))
    end

    def datasets
      by_kind = lines.group_by { %i[list claude index].include?(it.kind) ? it.kind : :rule }
      [*colored(by_kind[:list], LIST_COLORS),
       *colored(by_kind[:rule], RULE_COLORS).map { it.merge(RULE_LINE, hidden: true) },
       *by_kind[:claude].to_a.map { claude_dataset(it) },
       sp500_dataset].compact.reject { it[:data].empty? }
    end

    def claude_dataset(line)
      dataset(line, Arena::LineChart::STRATEGY_COLORS[line.key]).merge(CLAUDE_LINE, hidden: true)
    end

    def colored(lines, colors)
      lines.to_a.each_with_index.map { |line, i| dataset(line, colors[i % colors.size]) }
    end

    def sp500_dataset
      return unless sp500

      dataset(sp500, Charts::OptionsBuilderService::INK_MUTED).merge(Charts::OptionsBuilderService::REFERENCE_LINE)
    end

    def dataset(line, color)
      { label: line_name(line), data: line.points.map { it&.round(2) }, borderColor: color, spanGaps: true }
    end

    def claude_lines
      agents = Arena::Agent.active.listed.where(user_id: nil, horizon: CLAUDE_HORIZON,
                                                strategy_key: Arena::StrategyRegistry.claude_keys)
                           .sort_by { Arena::StrategyRegistry.claude_keys.index(it.strategy_key) }
      rounds = year_rounds(agents)
      standings = Arena::Standing.of(rounds.values)
      snapshots = claude_snapshots(rounds.values)
      agents.filter_map do |agent|
        round = rounds[agent.id]
        claude_line(agent, round, standings[round.id], snapshots[round.id]) if round
      end
    end

    def year_rounds(agents)
      opened = Date.new(year, 1, 1)
      Arena::Round.where(arena_agent_id: agents.map(&:id), horizon: CLAUDE_HORIZON,
                         started_on: opened..(opened + FIRST_WEEK), ends_on: Date.new(year, 12, 31))
                  .index_by(&:arena_agent_id)
    end

    # The figure its own page gives: the round's, once settled, or the one at its last turn.
    def claude_line(agent, round, standing, snapshots)
      change = round.status_open? ? standing&.return_pct : round.return_pct
      ClaudeLine.new(key: agent.strategy_key, agent: agent, change: change&.to_f, valued_on: standing&.on,
                     points: claude_points(round, snapshots || []))
    end

    def claude_snapshots(rounds)
      return {} unless begun? && rounds.any?

      Arena::Snapshot.where(arena_round_id: rounds.map(&:id), date: ..as_of).order(:date)
                     .pluck(:arena_round_id, :date, :total_value).group_by(&:first)
    end

    def claude_points(round, snapshots)
      return [] unless begun?

      index = -1
      race.days.map do |day|
        index += 1 while index + 1 < snapshots.size && snapshots[index + 1][1] <= day
        ((snapshots[index].last / round.starting_cash) - 1).to_f * 100 unless index.negative?
      end
    end

    def assets
      @assets ||= Asset.where(symbol: lines.flat_map { it.holdings.map(&:symbol) }).index_by(&:symbol)
    end

    def session
      @session ||= RaceSession.new(lists, index: RaceService::INDEX)
    end
  end
end
