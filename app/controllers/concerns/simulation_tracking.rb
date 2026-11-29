# frozen_string_literal: true

module SimulationTracking
  extend ActiveSupport::Concern

  COOKIE_NAME = :investment_simulation_count

  included do
    helper_method :simulation_count, :simulation_limit_reached?, :remaining_simulations, :simulation_limit_message
  end

  def simulation_count
    @simulation_count ||= current_simulation_count_from_cookie
  end

  def simulation_limit_reached?
    return false if user_signed_in?

    simulation_count >= Entitlement.daily_simulation_limit(current_user)
  end

  def remaining_simulations
    return nil if user_signed_in?

    [Entitlement.daily_simulation_limit(current_user) - simulation_count, 0].max
  end

  def simulation_limit_message
    if simulation_limit_reached?
      I18n.t("investment_simulations.form.sign_up_prompt")
    else
      I18n.t("investment_simulations.form.remaining", count: remaining_simulations)
    end
  end

  private

  def current_simulation_count_from_cookie
    cookie_data = parse_simulation_cookie
    return 0 if cookie_data.nil? || cookie_data["date"] != Date.current.to_s

    cookie_data["count"].to_i
  end

  def parse_simulation_cookie
    return nil if cookies[COOKIE_NAME].blank?

    JSON.parse(cookies[COOKIE_NAME])
  rescue JSON::ParserError
    nil
  end

  def increment_simulation_count
    new_count = simulation_count + 1
    cookies[COOKIE_NAME] = {
      value: { count: new_count, date: Date.current.to_s }.to_json,
      expires: Date.current.end_of_day
    }
    @simulation_count = new_count
  end
end
