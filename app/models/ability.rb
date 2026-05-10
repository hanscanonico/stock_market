# frozen_string_literal: true

class Ability
  include CanCan::Ability

  DAILY_SIMULATION_LIMIT = 5

  def initialize(user, options = {})
    simulation_count = options.fetch(:simulation_count, 0).to_i

    if user&.admin?
      Assets::Base.asset_classes.each do |klass|
        can :manage, klass
      end
      can :access, :admin_panel
    end

    if user
      grant_registered_abilities(user)
    elsif simulation_count < DAILY_SIMULATION_LIMIT
      can :simulate, :investment
    end
  end

  private

  def grant_registered_abilities(user)
    can :view_full_history, :asset
    can :compare_chart, :asset
    can :view_sma, :asset
    can :view_ema, :asset
    can :view_rsi, :asset
    can :view_macd, :asset
    can :view_bollinger_bands, :asset
    can :view_stochastic, :asset
    can :view_atr, :asset
    can :view_adx, :asset
    can :simulate, :investment
    can :manage, WatchlistItem, user_id: user.id
    can :manage, Holding, user_id: user.id

    return unless user.pro?

    can :select_currency, :asset
    can :compare_simulation, :investment
    can :select_sma_period, :asset
    can :select_ema_period, :asset
    can :select_rsi_period, :asset
    can :select_macd_period, :asset
    can :select_bollinger_bands_period, :asset
    can :select_stochastic_period, :asset
    can :select_atr_period, :asset
    can :select_adx_period, :asset
  end
end
