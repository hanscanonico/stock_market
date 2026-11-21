# frozen_string_literal: true

namespace :yahoo do
  desc "Record Yahoo's chart answers for the Yahoo adapter's spec fixtures that don't exist yet " \
       "(live requests, see ADR 0010)"
  task record_fixtures: :environment do
    recorded = PriceSources::YahooFixtureRecorderService.call
    recorded.each { |name, recording| puts "#{name}: #{recording['symbol']} answered #{recording['status']}" }
    puts "Recorded #{recorded.size} new fixtures in #{PriceSources::YahooFixtureRecorderService::DIRECTORY}"
  end
end
