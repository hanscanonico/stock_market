# frozen_string_literal: true

module ErrorsHelper
  def places_to_start
    [[t("nav.assets"), instruments_path], [t("nav.movers"), movers_path], [t("nav.performers"), performers_path],
     [t("nav.markets"), markets_path], [t("compare.index.title"), comparisons_path], [t("nav.articles"), articles_path]]
  end

  # The answer to a form that Turbo sent: the page stays as it is, with what was typed.
  def error_message_stream(message)
    turbo_stream.update("toast_container", partial: "shared/toast", locals: { message:, type: "error", lasting: true })
  end
end
