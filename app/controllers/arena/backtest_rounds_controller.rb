# frozen_string_literal: true

module Arena
  class BacktestRoundsController < ApplicationController
    def show
      @page = Arena::BacktestRoundPage.build(token: params[:backtest_token], position: params[:position],
                                             paginate: method(:pagy))
    end
  end
end
