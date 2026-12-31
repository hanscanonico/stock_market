# frozen_string_literal: true

# The site's own sentences on a Claude model's monthly round, written from the figures its letter keeps.
module ArenaLettersHelper
  def arena_letter_summary(letter)
    facts = letter.facts
    sp500 = arena_letter_figure(facts, "sp500_return")
    sentences = [t(sp500 ? "result" : "result_alone", scope: "arena.letters.summary", agent: facts["agent"],
                                                      month: arena_letter_text(facts["month"]),
                                                      return: arena_letter_figure(facts, "return"), sp500:)]
    sentences += facts["purchases"].map do |purchase|
      t(purchase["role"], scope: "arena.letters.summary", name: arena_letter_text(purchase["name"]),
                          result: arena_letter_text(purchase["result"]))
    end
    without = arena_letter_figure(facts, "return_without_best")
    sentences << t("arena.letters.summary.without_best", return: without) if without
    safe_join(sentences, " ")
  end

  def arena_letter_missing(letter)
    t(letter.status_failed? ? "failed" : "pending", scope: "arena.letters.missing",
                                                    model: arena_model_name(letter.model))
  end

  private

  def arena_letter_figure(facts, id) = facts.dig("figures", id)&.then { arena_letter_text(it) }

  def arena_letter_text(texts) = texts[I18n.locale.to_s] || texts["en"]
end
