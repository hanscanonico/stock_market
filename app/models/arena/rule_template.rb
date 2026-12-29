# frozen_string_literal: true

module Arena
  # Ready-made rulebooks to start from, in config/arena_rule_templates.yml. +guide+ is the article that explains one.
  RuleTemplate = Data.define(:key, :guide, :config) do
    def self.all
      @all ||= YAML.load_file(Rails.root.join("config/arena_rule_templates.yml"))
                   .map { |key, fields| new(key: key, guide: fields["guide"], config: fields.except("guide")) }
    end

    # The one most people know for a single index or stock.
    def self.for_one_asset
      find("200_day_average")
    end

    def self.default
      all.first
    end

    def self.find(key)
      all.find { |template| template.key == key }
    end

    def self.explained_by(article)
      all.select { |template| template.guide == article.id }
    end

    def name = I18n.t("arena.rule_templates.#{key}.name")
    def pitch = I18n.t("arena.rule_templates.#{key}.pitch")
    def rule_on(asset) = I18n.t("arena.rule_templates.#{key}.rule", asset: asset)
    def slug = key.dasherize
    def article = Article.find(guide)

    # Its stored result, without the long series.
    def example(symbol: nil)
      Backtest.status_succeeded.without_series.find_by(example_key: key, example_symbol: symbol)
    end
  end
end
