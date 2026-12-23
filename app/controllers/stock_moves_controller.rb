# frozen_string_literal: true

class StockMovesController < ApplicationController
  def index
    @page = StockMoves::YearPage.running
  end

  def show
    year = params[:year].to_i
    return redirect_to stock_moves_path if StockMoves::YearPage.unfinished?(year)

    @page = StockMoves::YearPage.finished(year)
  end
end
