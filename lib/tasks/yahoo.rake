# frozen_string_literal: true

namespace :yahoo do
  desc "Record Yahoo's chart answers as the Yahoo adapter's spec fixtures (live requests, see ADR 0010)"
  task record_fixtures: :environment do
    recordings = PriceSources::YahooFixtureRecorderService.call
    recordings.each { |name, recording| puts "#{name}: #{recording['symbol']} answered #{recording['status']}" }
    puts "Wrote #{recordings.size} fixtures to #{PriceSources::YahooFixtureRecorderService::DIRECTORY}"
  end

  desc "Compare yfinance with the Ruby Yahoo adapter over every configured symbol's full history " \
       "(live requests, paced; rerun to resume or retry)"
  task compare: :environment do
    summary = PriceSources::YahooComparisonService.call
    counts = %i[clean different retry pending].map { |verdict| "#{summary[verdict] || 0} #{verdict}" }.join(", ")
    puts "#{summary[:symbols]} symbols: #{counts}. Report: #{summary[:report]}"
    puts "Stopped for the nightly import window; rerun after 05:45 UTC." if summary[:stopped]
  end
end
