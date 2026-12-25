# frozen_string_literal: true

module FormErrorsHelper
  # +fields+ are those of the form: ApplicationFormBuilder writes their errors under each.
  def errors_without_field(record, fields)
    record.errors.reject { |error| fields.include?(error.attribute) }.map(&:full_message)
  end
end
