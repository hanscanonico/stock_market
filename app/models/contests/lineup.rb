# frozen_string_literal: true

module Contests
  # Every line of a contest: the players', then the three that always play.
  class Lineup
    HOUSE = %i[sp500 monkey claude].freeze
    INDEX = StockPicksRaces::RaceService::INDEX
    CLAUDE = "claude_opus"

    Line = Data.define(:key, :kind, :name, :asset_ids) do
      def house? = kind != :player
    end

    def self.name_of(kind, locale = I18n.locale)
      I18n.t("contests.lines.#{kind}", locale: locale, model: Arena::StrategyRegistry.label_for(CLAUDE))
    end

    def self.house_names = HOUSE.flat_map { |kind| I18n.available_locales.map { name_of(kind, it) } }

    def initialize(contest, players: contest.players, index_id: Asset.where(symbol: INDEX).pick(:id))
      @contest = contest
      @players = players
      @index_id = index_id
    end

    def lines
      @lines ||= [*players, house(:sp500, [@index_id].compact), house(:monkey, @contest.monkey_asset_ids),
                  house(:claude, @contest.claude_asset_ids)]
    end

    attr_reader :index_id

    def players = @players.map { Line.new("player-#{it.id}", :player, it.nickname, it.asset_ids) }

    def asset_ids = lines.flat_map(&:asset_ids).uniq

    private

    def house(kind, asset_ids) = Line.new(kind.to_s, kind, self.class.name_of(kind), Array(asset_ids))
  end
end
