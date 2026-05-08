# frozen_string_literal: true

class HoldingsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_holding, only: %i[edit update destroy]

  def index
    all_holdings = current_user.holdings.includes(:asset).load
    @available_currencies = all_holdings.map(&:currency).uniq.sort
    @selected_currency = params[:currency].presence&.upcase
    if @selected_currency.nil? || @available_currencies.exclude?(@selected_currency)
      @selected_currency = @available_currencies.first
    end

    rates = Currencies::ConverterService.rates_to(@selected_currency, @available_currencies)
    @pagy, @holdings = pagy(current_user.holdings.includes(:asset))
    @summary = Investments::PortfolioCalculatorService.call(
      holdings: all_holdings, display_currency: @selected_currency, rates: rates
    )
  end

  def new
    @holding = Holding.new
    load_assets
    preseleced_symbol = params[:symbol]
    @preselected_asset = Assets::All.find_by(symbol: preseleced_symbol) if preseleced_symbol.present?
  end

  def asset_info
    @asset = Assets::Base.find_by_symbol(params[:symbol]) if params[:symbol].present?
  end

  def asset_options
    category = params[:category]
    @filtered_assets = Assets::All.order(:name)
    @filtered_assets = @filtered_assets.by_type(category) if category.present? && category != "all"
    @selected_symbol = params[:selected]
    render partial: "asset_main_select", layout: false
  end

  def edit; end

  def create
    asset = Assets::Base.find_by_symbol(holding_params[:symbol])

    unless asset
      @holding = Holding.new(holding_params.except(:symbol))
      @holding.errors.add(:base, :asset_not_found)
      load_assets
      render :new, status: :unprocessable_content and return
    end

    @holding = current_user.holdings.build(
      holding_params.except(:symbol).merge(
        asset_type: asset.class.name,
        asset_id: asset.id,
        currency: asset.currency
      )
    )

    if @holding.save
      redirect_to holdings_path, notice: t("portfolio.flash.created")
    else
      load_assets
      render :new, status: :unprocessable_content
    end
  end

  def update
    if @holding.update(update_params)
      redirect_to holdings_path, notice: t("portfolio.flash.updated")
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @holding.destroy!
    redirect_to holdings_path, notice: t("portfolio.flash.deleted")
  end

  private

  def set_holding
    @holding = current_user.holdings.find(params[:id])
    authorize! :manage, @holding
  end

  def load_assets
    @assets = Assets::All.order(:name)
  end

  def holding_params
    params.expect(holding: %i[symbol shares average_price])
  end

  def update_params
    params.expect(holding: %i[shares average_price])
  end
end
