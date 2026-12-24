# frozen_string_literal: true

module Arena
  # Two ready-made strategies with a page that compares them, at /alpha-arena/compare/:slug.
  StrategyPair = Data.define(:slug, :strategies) do
    def self.find(slug) = self::ALL.find { |pair| pair.slug == slug }
    def self.with(template) = self::ALL.select { |pair| pair.strategies.include?(template.key) }

    def name = I18n.t(slug, scope: "arena.compare.pairs")
    def templates = strategies.map { |key| RuleTemplate.find(key) }
    def others = self.class::ALL - [self]
    def to_param = slug
  end

  StrategyPair::ALL = YAML.load_file(Rails.root.join("config/arena_strategy_pairs.yml"))
                          .map { |slug, keys| StrategyPair.new(slug: slug, strategies: keys) }.freeze
end
