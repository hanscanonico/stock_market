# frozen_string_literal: true

class MarketEventsController < ApplicationController
  def index
    @page = MarketEvents::IndexPage.build(symbol: params[:symbol], event: params[:event])
    redirect_to market_event_path(@page.asset.symbol, @page.event) if @page.asset && @page.event
  end

  def show
    @page = MarketEvents::ShowPage.build(symbol: params[:symbol], event: params[:event])
    return if @page.asset.symbol == params[:symbol]

    redirect_to market_event_path(@page.asset.symbol, @page.event), status: :moved_permanently
  end
end
