# frozen_string_literal: true

module ErrorsHelper
  def places_to_start
    [[t("nav.all_prices"), instruments_path], [t("nav.movers"), movers_path], [t("nav.performers"), performers_path],
     [t("nav.markets"), markets_path], [t("compare.index.title"), comparisons_path], [t("nav.articles"), articles_path]]
  end

  # The answer to a form that Turbo sent: the page stays as it is, with what was typed.
  def error_message_stream(message) = turbo_stream.update("toast_container", error_toast(message))

  def error_toast(message) = render("shared/toast", message:, type: "error", lasting: true)

  # Where messages go on a page drawn for the account signed in now, or drawn for a guest like now.
  def messages_of_this_reader = "#toast_container[data-account='#{current_user&.id}']"
  def messages_of_another_reader = "#toast_container:not([data-account='#{current_user&.id}'])"

  def another_reader_message
    return t("error_pages.in_place.signed_in_since_html", page: page_of_the_form) if user_signed_in?

    t("error_pages.in_place.signed_out_since_html", page: page_of_the_form)
  end
end
