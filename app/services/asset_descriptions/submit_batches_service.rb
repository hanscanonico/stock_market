# frozen_string_literal: true

module AssetDescriptions
  # Submits one Message Batch request per (asset, locale) pair still lacking a
  # description, recording an AssetDescriptionBatch per batch created. Results
  # arrive asynchronously (up to 24h); AssetDescriptions::ImportBatchesService
  # stores them. Pairs already requested in a not-yet-imported batch count as
  # covered, so rerunning before an import does not pay for them twice.
  # Returns the AssetDescriptionBatch records created.
  class SubmitBatchesService
    include AnthropicClient

    MODEL = "claude-opus-5-5"
    MAX_TOKENS = 4000
    # API ceiling on requests per Message Batch.
    MAX_REQUESTS_PER_BATCH = 100_000
    DEFAULT_LOCALES = %w[en fr].freeze

    def self.call(**)
      new(**).call
    end

    def initialize(categories: nil, locales: DEFAULT_LOCALES, only_missing: true, limit: nil,
                   client: nil, batch_size: MAX_REQUESTS_PER_BATCH)
      @categories = Array(categories).map(&:to_s)
      @locales = Array(locales).map(&:to_s)
      @only_missing = only_missing
      @limit = limit
      @client = client
      @batch_size = batch_size
      validate!
    end

    def call
      requests.each_slice(@batch_size).map { |slice| submit(slice) }
    end

    private

    def validate!
      unknown_categories = @categories - Asset::CATEGORIES
      raise ArgumentError, "Unknown categories: #{unknown_categories.join(', ')}" if unknown_categories.any?

      unknown_locales = @locales - Prompt::LANGUAGES.keys
      raise ArgumentError, "Unsupported locales: #{unknown_locales.join(', ')}" if unknown_locales.any?
    end

    def client
      @client ||= default_anthropic_client
    end

    def submit(slice)
      batch = client.messages.batches.create(requests: slice)
      AssetDescriptionBatch.create!(
        anthropic_batch_id: batch.id,
        status: batch.processing_status.to_s,
        request_count: slice.size,
        custom_ids: slice.pluck(:custom_id),
        submitted_at: Time.current
      )
    end

    def requests
      pending = assets.flat_map do |asset|
        @locales.filter_map do |locale|
          custom_id = custom_id_for(asset.id, locale)
          request_for(asset, locale, custom_id) unless covered.include?(custom_id)
        end
      end
      @limit ? pending.first(@limit) : pending
    end

    def request_for(asset, locale, custom_id)
      prompt = Prompt.new(asset: asset, locale: locale)
      {
        custom_id: custom_id,
        params: {
          model: MODEL,
          max_tokens: MAX_TOKENS,
          output_config: { effort: :low },
          system_: Prompt::SYSTEM,
          messages: [{ role: "user", content: prompt.user_message }]
        }
      }
    end

    def assets
      scope = Asset.order(:id)
      return scope if @categories.empty?

      scope.where(assetable_type: @categories.map { |category| "Assets::#{category.classify}" })
    end

    def covered
      @covered ||= @only_missing ? (described_custom_ids + pending_custom_ids).to_set : Set.new
    end

    def described_custom_ids
      AssetDescription.where(locale: @locales).pluck(:asset_id, :locale)
                      .map { |asset_id, locale| custom_id_for(asset_id, locale) }
    end

    def pending_custom_ids
      AssetDescriptionBatch.unimported.pluck(:custom_ids).flatten
    end

    def custom_id_for(asset_id, locale)
      "asset-#{asset_id}-#{locale}"
    end
  end
end
