# frozen_string_literal: true

class StockAlertsController < ApplicationController
  def show
    @page = StockAlerts::ShowPage.build
  end
end
