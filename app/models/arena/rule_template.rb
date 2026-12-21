# frozen_string_literal: true

module Arena
  # Ready-made rulebooks to start from, in config/arena_rule_templates.yml.
  RuleTemplate = Data.define(:key, :config) do
    def self.all
      @all ||= YAML.load_file(Rails.root.join("config/arena_rule_templates.yml"))
                   .map { |key, config| new(key: key, config: config) }
    end

    def self.default
      all.first
    end

    def self.find(key)
      all.find { |template| template.key == key }
    end

    def name = I18n.t("arena.rule_templates.#{key}.name")
    def pitch = I18n.t("arena.rule_templates.#{key}.pitch")
  end
end
