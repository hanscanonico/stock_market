# frozen_string_literal: true

class MarketDaysController < ApplicationController
  # The date picker leads here: any day opens its session, or the last one before it.
  def index
    day = [asked_day || trading_days.last, Markets::TradingDays::FIRST].compact.max
    redirect_to address_of(day)
  end

  def show
    day = Date.new(params[:year].to_i, params[:month].to_i, params[:day].to_i)
    raise ActiveRecord::RecordNotFound if day.future? || trading_days.at(day).nil?

    address = address_of(day)
    return redirect_to address unless address == helpers.market_day_address(day)

    @page = Markets::DayPage.build(day: day, trading_days: trading_days)
  rescue Date::Error
    raise ActiveRecord::RecordNotFound
  end

  private

  def trading_days = @trading_days ||= Markets::TradingDays.new

  # Until its closes are in, a session is on the page of the current prices.
  def address_of(day)
    session = trading_days.at(day) if trading_days.last && day <= trading_days.last
    session ? helpers.market_day_address(session) : current_markets_path
  end

  def asked_day
    Date.iso8601(params[:date].to_s)
  rescue ArgumentError
    nil
  end
end
