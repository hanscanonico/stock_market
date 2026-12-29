# frozen_string_literal: true

module Arena
  # What a test can start from: a few strategies of the same kind as the one in the form, then all the others.
  class FormExamples
    SHOWN = 4
    FRAME = "test_examples"

    Choice = Data.define(:name, :params, :chosen)

    def initialize(form)
      @form = form
    end

    # Of the form's own kind: the first ones, and the one in the form wherever it stands.
    def shown
      @shown ||= by_kind.fetch(@form.kind).then { |choices| choices.first(SHOWN) | choices.select(&:chosen) }
    end

    # { kind => choices }
    def others = by_kind.transform_values { |choices| choices - shown }.compact_blank

    private

    def by_kind
      @by_kind ||= { "rules" => rules, **Classic.all.group_by(&:section).transform_values { |known| classics(known) },
                     "arena" => arena_strategies }
    end

    # In the home page's order for its own.
    def rules
      (TestedIdea::IDEAS.map { |key| RuleTemplate.find(key) } | RuleTemplate.all).map do |template|
        Choice.new(name: template.name, params: @form.template_params(template), chosen: template == @form.template)
      end
    end

    def classics(known)
      known.map do |classic|
        Choice.new(name: classic.name, params: classic.form_params, chosen: classic == @form.classic)
      end
    end

    def arena_strategies
      StrategyRegistry.replayable.reject { |_key, entry| entry.recipe }.keys.map(&:to_s).map do |key|
        Choice.new(name: StrategyRegistry.label_for(key), params: { strategy_key: key },
                   chosen: key == @form.selected_strategy_key)
      end
    end
  end
end
