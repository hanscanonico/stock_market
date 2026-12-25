# frozen_string_literal: true

module Arena
  # The Arena's pages ask here for their figures at current prices.
  class LiveStandingsController < ApplicationController
    include QuoteRequests
    include OpenPageRequests

    before_action { head :not_found unless LiveQuotes::Board.enabled? }
    before_action :members_only, only: :mine

    def board
      @leaderboard = LeaderboardPage.build(params: params.permit(:horizon))
      answer_with(@leaderboard.live)
    end

    def claude
      @standings = ClaudeStandings.build(horizon: params[:horizon])
      return head(:no_content) unless @standings.shown?

      answer_with(@standings.live)
    end

    def show
      @agent_page = AgentPage.build(slug: params.expect(:slug), viewer: current_user, at_current_prices: true)
      return head(:not_found) if @agent_page.round.nil?

      answer_with(@agent_page.live)
    end

    def mine
      @page = MyAgentsPage.build(user: current_user)
      answer_with(@page.live)
    end

    def picks
      @page = StockPicksPage.build
      return head(:not_found) if @page.nil?

      answer_with(@page.live)
    end

    def signals
      @page = SignalsPage.build
      return head(:not_found) if @page.nil?

      answer_with(@page.now)
    end

    def asset_signals
      @page = AssetStrategiesPage.build(asset: params.expect(:asset))
      answer_with(@page.now)
    end

    def test_signal
      example = Example.find_by_path(slug: params.expect(:slug), asset: params.expect(:asset))
      test = Backtest.asset_examples.without_series.with_last_trade.find_by(example.key) if example
      @now = SignalsNow.for_test(test) if test
      return head(:not_found) if @now.nil?

      answer_with(@now)
    end

    private

    def answer_with(live)
      ask_for_list(live)
      answer_until(live.next_update)
      head :ok if live.awaited?
    end
  end
end
