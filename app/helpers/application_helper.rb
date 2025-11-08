# frozen_string_literal: true

module ApplicationHelper
  def date_input_field(form:, field_name:, label_text:, value: nil)
    render "shared/date_input",
           form: form,
           field_name: field_name,
           label_text: label_text,
           field_value: value
  end
end
