# frozen_string_literal: true

module Assistant
  class CreateSavedScreener < Tool
    include Condition

    tool_name "create_saved_screener"
    title "Save a screener"
    description "Saves a condition like that of run_screener, to find the assets that meet it once a day. " \
                "Pro also emails the new matches."
    takes({ name: { type: "string", minLength: 1, maxLength: 80 }, **CONDITION, category: CATEGORY },
          required: ["name", *NEEDED])
    annotations(**WRITES, idempotent_hint: false)

    def answer(name:, category: "all", **condition)
      attributes = { name: name, category: category, **condition_of(**condition) }
      saved = Screeners::SaveService.call(user: user, attributes: attributes)
      refuse(saved) unless saved.persisted?

      { saved_screener: "created", **SavedScreenerFacts.of(saved), page: address_of(:saved_screeners_path) }
    end

    private

    def refuse(saved)
      limit = Entitlement.saved_screener_limit(user)
      raise Refusal, over_the_limit(limit) if limit && saved.errors.of_kind?(:base, :saved_screener_quota_exceeded)

      raise Refusal, I18n.t("assistant.not_saved", reason: saved.errors.full_messages.to_sentence)
    end

    def over_the_limit(limit)
      I18n.t("assistant.limits.saved_screeners", count: limit, url: pricing_url,
                                                 saved: address_of(:saved_screeners_path))
    end
  end
end
