# frozen_string_literal: true

class CurrencyReturnsController < ApplicationController
  def index
    @page = CurrencyReturns::Page.build(currency: params[:currency], period: params[:period])
  end
end
