# frozen_string_literal: true

module Arena
  # Which house analysts' lists the new names among some agents' first picks came from, by model version, and what
  # the names on each list did next, chosen or not.
  class ShortlistChoices
    ENOUGH_DECISIONS = 30
    LOSERS = :dog_of_week

    # +shares+ maps each model to the % of its new choices that the analyst offered, nil before it has enough.
    Rule = Data.define(:key, :label, :chosen, :shares, :outcome)
    # A version's new choices, and the % of them from the analysts that look for rising and for falling prices.
    Version = Data.define(:model, :chosen, :rising_pct, :falling_pct)

    def self.build(agent_ids:) = new(agent_ids: agent_ids)

    def initialize(agent_ids:)
      @agent_ids = agent_ids
    end

    delegate :any?, to: :totals
    def since = totals.map(&:since).min

    def losers_offered = offers_of(LOSERS).sum(&:offered)
    def losers_chosen = offers_of(LOSERS).sum(&:chosen)

    # Model versions apart, as the rounds they opened: a newer one may choose differently.
    def models
      @models ||= totals.map(&:model).sort_by { |model| [family_rank(model), version_of(model)] }
    end

    def chosen_by(model) = total(model).chosen
    def enough?(model) = total(model).decisions >= ENOUGH_DECISIONS
    def any_enough? = models.any? { |model| enough?(model) }

    # Every version with enough decisions to tell, earlier ones too.
    def ready_versions = models.select { |model| enough?(model) }.map { |model| version(model) }

    # The versions playing the rounds starting now that are still too new to tell.
    def too_new = (models & StrategyRegistry.claude_models).reject { |model| enough?(model) }

    def too_new_since = too_new.map { |model| total(model).since }.min

    def rules
      @rules ||= ShortlistService::HOUSE_ANALYSTS.map { |key| rule(key) }.sort_by.with_index { |rule, i| [-rule.chosen, i] }
    end

    def measured_rules = rules.select { |rule| rule.outcome&.cases&.positive? }
    def paid_out = measured_rules.sum { |rule| rule.outcome.paid_out }
    def left_out = rules.sum { |rule| rule.outcome&.left_out.to_i }

    private

    def version(model)
      row = total(model)
      Version.new(model: model, chosen: row.chosen, rising_pct: share(row.rising, row.chosen),
                  falling_pct: share(row.falling, row.chosen))
    end

    def rule(key)
      offers = offers_of(key)
      shares = models.index_with do |model|
        share(offers.select { |offer| offer.model == model }.sum(&:chosen), chosen_by(model)) if enough?(model)
      end
      Rule.new(key: key, label: StrategyRegistry.fetch(key).label, chosen: offers.sum(&:chosen), shares: shares,
               outcome: outcomes.find { |row| row.analyst == key.to_s })
    end

    def family_of(model) = model.split("-")[1]
    def version_of(model) = Gem::Version.new(model.split("-").drop(2).join("."))

    def family_rank(model)
      families = StrategyRegistry.claude_keys.map { |key| key.delete_prefix("claude_") }
      families.index(family_of(model)) || families.size
    end

    def total(model) = totals.find { |total| total.model == model }
    def offers_of(key) = result.offers.select { |offer| offer.analyst == key.to_s }
    def share(part, whole) = whole.zero? ? nil : part * 100.0 / whole

    def totals = result.totals
    def result = @result ||= ShortlistChoicesService.call(agent_ids: @agent_ids)
    def outcomes = @outcomes ||= ShortlistOutcomesService.call(agent_ids: @agent_ids)
  end
end
