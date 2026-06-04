# frozen_string_literal: true

namespace :arena do
  desc "Create Alpha Arena house agents and open their current rounds"
  task seed: :environment do
    agents = Arena::BootstrapService.call
    puts "Alpha Arena: #{agents.size} house agents ready."
    Arena::DailyJob.perform_now
    puts "Alpha Arena: opened current rounds for all agents."
  end
end
