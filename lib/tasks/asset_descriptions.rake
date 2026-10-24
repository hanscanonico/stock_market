# frozen_string_literal: true

namespace :asset_descriptions do
  desc "Submit Message Batches generating AI asset descriptions " \
       "(ENV: CATEGORY=stock,crypto LOCALES=en,fr LIMIT=10 ALL=1 to regenerate existing)"
  task submit: :environment do
    options = {
      categories: ENV["CATEGORY"].presence&.split(","),
      locales: ENV["LOCALES"].presence&.split(","),
      limit: ENV["LIMIT"].presence&.to_i,
      only_missing: ENV["ALL"] != "1"
    }.compact

    batches = AssetDescriptions::SubmitBatchesService.call(**options)
    if batches.empty?
      puts "Nothing to submit: every selected asset already has a description."
    else
      batches.each { |batch| puts "Submitted #{batch.anthropic_batch_id} (#{batch.request_count} requests)" }
      puts "Batches can take up to 24h. Run asset_descriptions:import later to store the results."
    end
  end

  desc "Import the results of every ended, not-yet-imported description batch (safe to rerun)"
  task import: :environment do
    imported = AssetDescriptions::ImportBatchesService.call
    imported.each do |batch|
      puts "Imported #{batch.anthropic_batch_id}: #{batch.succeeded_count} stored, #{batch.failed_count} failed"
    end

    pending = AssetDescriptionBatch.unimported.count
    puts "#{imported.size} batch(es) imported, #{pending} still pending."
  end

  desc "List description batches with their counts"
  task status: :environment do
    batches = AssetDescriptionBatch.order(:id)
    puts "No description batches submitted yet." if batches.none?

    batches.each do |batch|
      imported = batch.imported_at ? "imported #{batch.imported_at.iso8601}" : "not imported"
      puts "#{batch.anthropic_batch_id}  status=#{batch.status}  requests=#{batch.request_count}  " \
           "succeeded=#{batch.succeeded_count}  failed=#{batch.failed_count}  " \
           "submitted #{batch.submitted_at&.iso8601}  #{imported}"
    end

    AssetDescription.group(:locale).count.each { |locale, count| puts "#{locale}: #{count} description(s) stored" }
  end
end
