# frozen_string_literal: true

# A field that the model refuses is marked, with the reason written under it.
class ApplicationFormBuilder < ActionView::Helpers::FormBuilder
  %i[text_field email_field password_field number_field].each do |field|
    define_method(field) do |attribute, options = {}|
      with_reasons(attribute, options) { |marked| super(attribute, marked) }
    end
  end

  def select(attribute, choices = nil, options = {}, html_options = {}, &)
    with_reasons(attribute, html_options) { |marked| super(attribute, choices, options, marked, &) }
  end

  def errors = object.try(:errors)&.objects.to_a

  # Those that no field drawn so far has said.
  def unsaid_errors = errors - said

  private

  def said = @said ||= []

  # The cursor goes to the first refused field, wherever the form puts it otherwise.
  def with_reasons(attribute, options)
    options = options.except(:autofocus) if errors.any?
    reasons = errors_on(attribute)
    return yield(options) if reasons.empty?

    options = options.merge(autofocus: said.empty?)
    said.concat(reasons)
    id = field_id(attribute, :error)
    text = @template.safe_join(reasons.map(&:full_message), @template.tag.br)
    @template.safe_join([yield(marked(options, id)), @template.tag.p(text, id: id, class: "form-error")])
  end

  # An asset left out is an error on "asset", for a field named "asset_id".
  def errors_on(attribute)
    names = [attribute.to_s, attribute.to_s.delete_suffix("_id")]
    errors.select { |error| names.include?(error.attribute.to_s) }
  end

  def marked(options, reason_id)
    aria = options.fetch(:aria, {})
    options.merge(class: [options[:class], "is-invalid"],
                  aria: { **aria, invalid: true, describedby: [reason_id, aria[:describedby]] })
  end
end
