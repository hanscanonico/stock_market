# frozen_string_literal: true

class Ability
  include CanCan::Ability

  DAILY_SIMULATION_LIMIT = 5

  def initialize(user, options = {})
    simulation_count = options.fetch(:simulation_count, 0).to_i

    if user&.admin?
      Asset.asset_classes.each do |klass|
        can :manage, klass
      end
      can :access, :admin_panel
    end

    return unless user.present? || simulation_count < DAILY_SIMULATION_LIMIT

    can :simulate, :investment
  end
end
