# frozen_string_literal: true

class Ability
  include CanCan::Ability

  def initialize(user, options = {})
    simulation_count = options.fetch(:simulation_count, 0).to_i

    can :compare_simulation, :investment

    if user&.admin?
      can :manage, Asset
      can :access, :admin_panel
    end

    if user
      grant_registered_abilities(user)
    elsif Entitlement.within_limit?(Entitlement.daily_simulation_limit(nil), simulation_count)
      can :simulate, :investment
    end
  end

  private

  def grant_registered_abilities(user)
    can :simulate, :investment
    can :use_screener, :asset
    can :manage, WatchlistItem, user_id: user.id
    can :manage, IndicatorAlert, user_id: user.id
    can :manage, PriceAlert, user_id: user.id
    can :manage, SavedScreener, user_id: user.id

    can :create, Arena::Backtest
    can :create_indicator_alert, :asset if Entitlement.alert_quota_left?(user)
    can :create_saved_screener, :asset if Entitlement.saved_screener_quota_left?(user)
    can :notify_saved_screener, :asset if Entitlement.notify_saved_screener?(user)
    can :create, Arena::Agent if Entitlement.arena_agent_quota_left?(user)
    can :create, Arena::Follow if Entitlement.arena_follow_quota_left?(user)
    can :publish, Arena::Agent if Entitlement.publish_arena_agent?(user)
    can :check_settings, Arena::Backtest, user_id: user.id if Entitlement.check_arena_settings?(user)
  end
end
