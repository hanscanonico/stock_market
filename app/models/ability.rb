# frozen_string_literal: true

class Ability
  include CanCan::Ability

  DAILY_SIMULATION_LIMIT = 5
  FREE_SCREENER_DAILY_LIMIT = 5
  FREE_ALERT_LIMIT = IndicatorAlert::FREE_ALERT_LIMIT

  def initialize(user, options = {})
    simulation_count = options.fetch(:simulation_count, 0).to_i

    grant_asset_chart_abilities
    can :compare_simulation, :investment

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

  def grant_asset_chart_abilities
    can :view_full_history, :asset
    can :compare_chart, :asset
    can :select_currency, :asset
    IndicatorConfig::REGISTRY.each_value do |config|
      can config.view_ability, :asset
      can config.select_ability, :asset if config.select_ability
    end
  end

  def grant_registered_abilities(user)
    can :simulate, :investment
    can :use_screener, :asset
    can :manage, WatchlistItem, user_id: user.id
    can :manage, IndicatorAlert, user_id: user.id
    can :manage, SavedScreener, user_id: user.id

    can :create, Arena::Backtest if Flipper.enabled?(:arena_backtests, user)
    can :create_indicator_alert, :asset if user.pro? || user.indicator_alerts.active.count < FREE_ALERT_LIMIT
    can :create_saved_screener, :asset if user.saved_screeners.count < saved_screener_limit(user)
    can :notify_saved_screener, :asset if user.pro?

    return unless user.pro?

    grant_pro_abilities
  end

  def grant_pro_abilities
    can :create, Arena::Agent
  end

  def saved_screener_limit(user)
    user.pro? ? SavedScreener::PRO_LIMIT : SavedScreener::FREE_LIMIT
  end
end
