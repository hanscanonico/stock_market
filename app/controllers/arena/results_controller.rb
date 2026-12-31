# frozen_string_literal: true

module Arena
  class ResultsController < ApplicationController
    def index
      @results = Arena::ResultsPage.build(params: params.permit(:horizon))
    end

    def show
      @round = Arena::FinishedRound.find(params.expect(:horizon).underscore, params.expect(:ends_on))
      @chart = Arena::RoundChart.build(@round)
      @decided = Arena::WhatDecided.build(@round)
      @letters = @round.horizon == "month" && Arena::Letter.of_month(@round.ends_on).exists?
    end
  end
end
