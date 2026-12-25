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

  private

  def with_reasons(attribute, options)
    reasons = reasons_against(attribute)
    return yield(options) if reasons.empty?

    id = field_id(attribute, :error)
    text = @template.safe_join(reasons, @template.tag.br)
    @template.safe_join([yield(marked(options, id)), @template.tag.p(text, id: id, class: "form-error")])
  end

  # An asset left out is an error on "asset", for a field named "asset_id".
  def reasons_against(attribute)
    errors = object.try(:errors)
    return [] if errors.blank?

    [attribute.to_s, attribute.to_s.delete_suffix("_id")].uniq.flat_map { errors.full_messages_for(it) }
  end

  def marked(options, reason_id)
    first = !@refused_one
    @refused_one = true
    aria = options.fetch(:aria, {})
    options.merge(class: [options[:class], "is-invalid"], autofocus: options[:autofocus] || first,
                  aria: { **aria, invalid: true, describedby: [reason_id, aria[:describedby]] })
  end
end
