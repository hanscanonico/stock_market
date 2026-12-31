# frozen_string_literal: true

module ArenaSectionsHelper
  # On agents and their rounds. The Arena's other pages test strategies on past prices.
  AGENT_PAGES = %w[arena arena/agents arena/claude arena/results arena/letters arena/stock_picks].freeze

  def arena_section? = AGENT_PAGES.include?(controller_path)
  def strategies_section? = controller_path.start_with?("arena/") && !arena_section?
  def strategies_nav_path = user_signed_in? ? arena_backtests_path : arena_examples_path
end
