# frozen_string_literal: true

class Ability
  include CanCan::Ability

  DAILY_SIMULATION_LIMIT = 5
  FREE_SCREENER_DAILY_LIMIT = 5
  FREE_ALERT_LIMIT = IndicatorAlert::FREE_ALERT_LIMIT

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
    can :use_screener, :asset
    can :manage, WatchlistItem, user_id: user.id
    can :manage, Holding, user_id: user.id
    can :manage, IndicatorAlert, user_id: user.id

    can :create_indicator_alert, :asset if user.pro? || user.indicator_alerts.active.count < FREE_ALERT_LIMIT

    return unless user.pro?

    grant_pro_abilities
  end

  def grant_view_abilities
    can :view_full_history, :asset
    can :compare_chart, :asset
    IndicatorConfig::REGISTRY.each_value do |config|
      can config.view_ability, :asset
    end
  end

  def grant_pro_abilities
    can :create, Arena::Agent
    can :select_currency, :asset
    can :compare_simulation, :investment
    IndicatorConfig::REGISTRY.each_value do |config|
      can config.select_ability, :asset if config.select_ability
    end
  end
end
