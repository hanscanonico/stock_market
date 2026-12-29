# frozen_string_literal: true

module SimulationTracking
  extend ActiveSupport::Concern

  COOKIE_NAME = :investment_simulation_count

  included do
    helper_method :simulation_limit_reached?, :remaining_simulations, :simulations_counted?
  end

  def simulation_count = simulations_of_the_day.size

  # A visitor hears of the limit once it has started to run.
  def simulations_counted? = !user_signed_in? && simulation_count.positive?

  def simulation_limit_reached?
    !Entitlement.within_limit?(Entitlement.daily_simulation_limit(current_user), simulation_count)
  end

  def remaining_simulations
    Entitlement.remaining(Entitlement.daily_simulation_limit(current_user), simulation_count)
  end

  private

  def simulation_counted?(fingerprint) = simulations_of_the_day.include?(fingerprint)

  # One read again, after a reload or in the other language, is counted once.
  def count_simulation(fingerprint)
    @simulations_of_the_day = simulations_of_the_day | [fingerprint]
    cookies[COOKIE_NAME] = {
      value: { date: Date.current.to_s, simulations: @simulations_of_the_day }.to_json,
      expires: Date.current.end_of_day
    }
  end

  def simulations_of_the_day
    @simulations_of_the_day ||= begin
      kept = parse_simulation_cookie
      kept.is_a?(Hash) && kept["date"] == Date.current.to_s ? Array(kept["simulations"]) : []
    end
  end

  def parse_simulation_cookie
    return nil if cookies[COOKIE_NAME].blank?

    JSON.parse(cookies[COOKIE_NAME])
  rescue JSON::ParserError
    nil
  end
end
