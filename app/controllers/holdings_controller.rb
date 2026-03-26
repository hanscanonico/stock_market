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

    rates = CurrencyConverter.rates_to(@selected_currency, @available_currencies)
    @pagy, @holdings = pagy(current_user.holdings.includes(:asset))
    @summary = PortfolioCalculator.call(holdings: all_holdings, display_currency: @selected_currency, rates: rates)
  end

  def new
    @holding = Holding.new
    @assets = AllAsset.order(:name)
    preseleced_symbol = params[:symbol]
    @preselected_asset = AllAsset.find_by(symbol: preseleced_symbol) if preseleced_symbol.present?
  end

  def edit
    @assets = AllAsset.order(:name)
  end

  def create
    asset = Asset.find_by_symbol(holding_params[:symbol])

    unless asset
      @holding = Holding.new(holding_params.except(:symbol))
      @holding.errors.add(:base, :asset_not_found)
      @assets = AllAsset.order(:name)
      render :new, status: :unprocessable_entity and return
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
      @assets = AllAsset.order(:name)
      render :new, status: :unprocessable_entity
    end
  end

  def update
    if @holding.update(update_params)
      redirect_to holdings_path, notice: t("portfolio.flash.updated")
    else
      @assets = AllAsset.order(:name)
      render :edit, status: :unprocessable_entity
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

  def holding_params
    params.expect(holding: %i[symbol shares average_price])
  end

  def update_params
    params.expect(holding: %i[shares average_price])
  end
end
