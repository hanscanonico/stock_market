# frozen_string_literal: true

module Arena
  # A well-known strategy that the site tests for everyone to read, from the file of its SECTION in config/. All of them
  # run over the same days, so that they can be compared.
  module Classic
    extend ActiveSupport::Concern
    include ReadyMade

    STARTS_ON = Date.new(2007, 6, 1) # the first month for which all of their funds have enough prices

    def self.kinds = [ClassicPortfolio, ClassicRotation]
    def self.all = kinds.flat_map(&:all)
    def self.find(id) = all.find { |classic| classic.id == id }

    # The one that a user wrote again, with or without trading costs.
    def self.same_as(strategy_key, config)
      settings = StrategyRegistry.tunable_settings(config)
      all.find do |classic|
        classic.strategy_key == strategy_key.to_s && StrategyRegistry.tunable_settings(classic.full_config) == settings
      end
    end

    included do
      attr_reader :id, :slug, :config, :recipe

      delegate :section, :strategy_key, to: :class
      delegate :symbols, to: :recipe
    end

    class_methods do
      def section = self::SECTION
      def strategy_key = self::STRATEGY
      def guides = self::GUIDES.map { |id| Article.find(id) }

      def all
        @all ||= YAML.load_file(Rails.root.join("config/arena_#{section}.yml")).map do |id, fields|
          new(id: id, slug: fields["slug"], config: config_of(fields.except("slug")))
        end
      end

      def for_slug(slug) = all.find { |classic| classic.slug == slug }

      private

      def config_of(fields) = fields
    end

    def initialize(id:, slug:, config:)
      @id = id
      @slug = slug
      @config = config
      @recipe = StrategyRegistry.recipe_in(config, key: strategy_key)
    end

    def name = text(:name)
    def in_text = text(:in_text)
    def idea = text(:idea)

    # What a test with +tested+ held: in its author's order, unless the file has changed since.
    def recipe_in(tested) = tested == full_config ? recipe : StrategyRegistry.recipe_in(tested, key: strategy_key)

    def key = { example_key: id, example_symbol: nil }
    def form_params = { strategy_key: strategy_key, config: config, starts_on: STARTS_ON.iso8601 }

    private

    def text(part) = I18n.t("arena.#{section}.all.#{id}.#{part}")
  end
end
