# frozen_string_literal: true

module Arena
  # The list trades from the closes of the next day on, the first that nobody knows yet on any market: docs/adr/0036.
  # Returns it saved, over any other sent that day, or with the errors that keep the agent from following it.
  class SetPicksService
    include Callable

    # +picks+ is { asset => why, or nil }, best first.
    def initialize(agent:, picks:, sent_by:, summary: nil)
      @agent = agent
      @picks = picks
      @sent_by = sent_by
      @summary = summary
    end

    def call
      @agent.with_lock do
        list = @agent.decisions.find_or_initialize_by(as_of: Date.current.tomorrow)
        list.assign_attributes(model: @sent_by, status: "succeeded", picks: picks, rationale: @summary.presence)
        check(list)
        list.save! if list.errors.none?
        list
      end
    end

    private

    def picks
      @picks.map { |asset, reason| { symbol: asset.symbol, asset_id: asset.id, reason: reason.presence }.compact }
    end

    def check(list)
      places = @agent.strategy.top_n
      if @agent.paused?
        list.errors.add(:base, :paused, agent: @agent.name, count: Entitlement::FREE_ARENA_AGENTS)
      elsif !@agent.takes_picks?
        list.errors.add(:base, :takes_no_picks, agent: @agent.name)
      elsif @picks.size > places
        list.errors.add(:base, :more_picks_than_places, agent: @agent.name, picks: @picks.size, count: places)
      elsif untradeable.any?
        list.errors.add(:base, :untradeable, symbols: untradeable.to_sentence)
      end
    end

    def untradeable
      @untradeable ||= begin
        assets = @picks.keys
        universe = UniverseService.new(agent: @agent, as_of: Date.current).tradeable
        (assets - universe.where(id: assets)).map(&:symbol)
      end
    end
  end
end
