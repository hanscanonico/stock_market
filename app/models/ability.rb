# frozen_string_literal: true

class Ability
  include CanCan::Ability

  DAILY_SIMULATION_LIMIT = 5

  def initialize(user, options = {})
    simulation_count = options.fetch(:simulation_count, 0).to_i

    if user&.admin?
      can :manage, Asset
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
    grant_view_abilities
    can :simulate, :investment
    can :manage, WatchlistItem, user_id: user.id
    can :manage, Holding, user_id: user.id

    return unless user.pro?

    grant_pro_abilities
  end

  def grant_view_abilities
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
    can :view_parabolic_sar, :asset
    can :view_ichimoku, :asset
    can :view_cci, :asset
    can :view_obv, :asset
    can :view_mfi, :asset
    can :view_williams_r, :asset
    can :view_vwap, :asset
    can :view_keltner_channels, :asset
    can :view_aroon, :asset
    can :view_stochastic_rsi, :asset
    can :view_supertrend, :asset
    can :view_donchian_channels, :asset
    can :view_cmf, :asset
    can :view_roc, :asset
    can :view_awesome_oscillator, :asset
    can :view_wma, :asset
    can :view_hma, :asset
    can :view_dema, :asset
    can :view_tema, :asset
    can :view_trix, :asset
  end

  def grant_pro_abilities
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
    can :select_mfi_period, :asset
    can :select_cci_period, :asset
    can :select_williams_r_period, :asset
    can :select_aroon_period, :asset
    can :select_stochastic_rsi_period, :asset
    can :select_donchian_channels_period, :asset
    can :select_cmf_period, :asset
    can :select_roc_period, :asset
    can :select_wma_period, :asset
    can :select_hma_period, :asset
    can :select_dema_period, :asset
    can :select_tema_period, :asset
    can :select_trix_period, :asset
  end
end
