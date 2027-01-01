# frozen_string_literal: true

module Arena
  # Sorts model ids such as "claude-opus-5-6" by family, in the registry's order, then by version.
  module ClaudeModelOrder
    def self.of(model)
      _, family, *version = model.split("-")
      families = StrategyRegistry.claude_keys.map { |key| key.delete_prefix("claude_") }
      [families.index(family) || families.size, Gem::Version.new(version.join("."))]
    end
  end
end
