# frozen_string_literal: true

module FormErrorsHelper
  # What no field says is written above the form. With nothing there, the page stays at the refused field.
  def form_with_errors(**)
    form = nil
    html = form_with(**) { |builder| yield(form = builder) }
    unsaid = form.unsaid_errors
    turbo_refreshes_with(scroll: :preserve) if unsaid.empty? && form.errors.any?
    safe_join([render("shared/form_errors", messages: unsaid.map(&:full_message)), html])
  end
end
