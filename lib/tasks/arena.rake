# frozen_string_literal: true

namespace :arena do
  desc "Create Alpha Arena house agents and open their current rounds"
  task seed: :environment do
    agents = Arena::BootstrapService.call
    puts "Alpha Arena: #{agents.size} house agents ready."
    Arena::DailyJob.perform_now
    puts "Alpha Arena: opened current rounds for all agents."
  end

  desc "DESTRUCTIVE: wipe house agents and their rounds, then recreate the full roster (user-created agents preserved)"
  task reset: :environment do
    house = Arena::Agent.where(user_id: nil)
    destroyed = house.count
    house.destroy_all # cascades to rounds → positions/trades/snapshots
    puts "Alpha Arena: destroyed #{destroyed} house agents and their history."

    agents = Arena::BootstrapService.call
    puts "Alpha Arena: recreated #{agents.size} house agents."
    Arena::DailyJob.perform_now
    puts "Alpha Arena: opened current rounds for all agents."
  end
end
