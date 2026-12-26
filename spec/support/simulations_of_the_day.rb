# frozen_string_literal: true

# What the browser of a guest keeps after some simulations.
module SimulationsOfTheDay
  def simulations_cookie(count, on: Date.current) = { date: on.to_s, simulations: Array.new(count, &:to_s) }.to_json
end

RSpec.configure { |config| config.include SimulationsOfTheDay }
