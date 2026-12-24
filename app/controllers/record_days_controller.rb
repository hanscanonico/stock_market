# frozen_string_literal: true

class RecordDaysController < ApplicationController
  def show
    @page = RecordDays::ShowPage.build(symbol: params[:symbol])
  end
end
