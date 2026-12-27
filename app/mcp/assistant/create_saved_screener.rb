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
      refuse(saved, because: :not_saved) unless saved.persisted?

      { saved_screener: "created", **SavedScreenerFacts.of(saved), page: address_of(:saved_screeners_path) }
    end
  end
end
