# frozen_string_literal: true

module AssetDescriptions
  class ImportBatchesService
    include AnthropicClient

    CUSTOM_ID_FORMAT = /\Aasset-(?<asset_id>\d+)-(?<locale>[a-z]+)\z/
    FAILED_STOP_REASONS = %i[refusal max_tokens].freeze

    def self.call(**)
      new(**).call
    end

    def initialize(client: nil)
      @client = client
    end

    def call
      AssetDescriptionBatch.unimported.order(:id).filter_map { |batch| import(batch) }
    end

    private

    def client
      @client ||= default_anthropic_client
    end

    def import(batch)
      remote = client.messages.batches.retrieve(batch.anthropic_batch_id)
      batch.update!(status: remote.processing_status.to_s)
      return unless remote.processing_status == :ended
      return close_archived(batch) if remote.archived_at

      entries = client.messages.batches.results_streaming(batch.anthropic_batch_id).to_a
      rows = rows_for_existing_assets(entries.filter_map { |entry| row_for(entry) })
      AssetDescription.upsert_all(rows, unique_by: %i[asset_id locale]) if rows.any?

      batch.update!(succeeded_count: rows.size, failed_count: entries.size - rows.size, imported_at: Time.current)
      batch
    end

    # Anthropic deletes the results after 29 days. Closing the batch lets its descriptions be asked for again.
    def close_archived(batch)
      batch.update!(failed_count: batch.request_count, imported_at: Time.current)
      batch
    end

    def row_for(entry)
      match = CUSTOM_ID_FORMAT.match(entry.custom_id)
      return unless match && I18n.available_locales.include?(match[:locale].to_sym)
      return unless entry.result.type == :succeeded

      message = entry.result.message
      return if FAILED_STOP_REASONS.include?(message.stop_reason)

      body = message.content.select { |block| block.type == :text }.map(&:text).join.strip
      return if body.blank?

      { asset_id: match[:asset_id].to_i, locale: match[:locale], body: body,
        model: message.model.to_s, generated_at: Time.current }
    end

    def rows_for_existing_assets(rows)
      asset_ids = Asset.where(id: rows.pluck(:asset_id)).pluck(:id).to_set
      rows.select { |row| asset_ids.include?(row[:asset_id]) }
    end
  end
end
