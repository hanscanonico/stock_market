# frozen_string_literal: true

module AssetDescriptions
  # Submits one Message Batch request per (asset, locale) pair still lacking a
  # description, recording an AssetDescriptionBatch per batch created. Results
  # arrive asynchronously (up to 24h); AssetDescriptions::ImportBatchesService
  # stores them. Returns the AssetDescriptionBatch records created.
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
        submitted_at: Time.current
      )
    end

    def requests
      pending = assets.flat_map do |asset|
        @locales.filter_map { |locale| request_for(asset, locale) unless existing.include?([asset.id, locale]) }
      end
      @limit ? pending.first(@limit) : pending
    end

    def request_for(asset, locale)
      prompt = Prompt.new(asset: asset, locale: locale)
      {
        custom_id: "asset-#{asset.id}-#{locale}",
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

    def existing
      @existing ||= if @only_missing
                      AssetDescription.where(locale: @locales).pluck(:asset_id, :locale).to_set
                    else
                      Set.new
                    end
    end
  end
end
