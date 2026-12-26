# frozen_string_literal: true

module PagerHelper
  # Pagy marks the current page by giving it as text.
  def pager_numbers(pagy, section)
    pagy.data_hash(data_keys: [:series])[:series].map do |item|
      case item
      when :gap then "…"
      when String then tag.span(item, class: "pager-number", aria: { current: "page" })
      else link_to item, pager_path(pagy, item, section), class: "pager-number"
      end
    end
  end

  # A step that leads nowhere keeps its place, so that the other one stays under the pointer.
  def pager_step(pagy, step, section)
    label = t("shared.pager.#{step}")
    number = pagy.public_send(step)
    return tag.a(label, class: "btn btn-outline", role: "link", aria: { disabled: true }) unless number

    link_to label, pager_path(pagy, number, section), class: "btn btn-outline", rel: step == :previous ? "prev" : "next"
  end

  # None for a list that is whole on the shortest page.
  def page_sizes(pagy)
    sizes = pagy.options[:available_limits]
    return [] if pagy.pages == 1 && pagy.count <= sizes.min

    # The address can ask for a size of its own: listed too, so the menu shows the one in use.
    (sizes | [pagy.limit]).sort
  end

  # What a form sends to come back to the same list, written as the links write it: "params[step]", "0.02".
  def list_fields(*dropped) = URI.decode_www_form(list_params(*dropped).to_query)

  private

  # Every list of the page goes back to its start: together, two lists would make an address for each pair of pages.
  def list_params(*dropped) = kept_params(*dropped).reject { |key, _| key.end_with?("page") }

  # A page of a list far down comes back to its +section+.
  def pager_path(pagy, number, section)
    query = list_params.merge(pagy.options[:page_key] => (number unless number == 1)).compact.to_query
    [[request.path, query.presence].compact.join("?"), section].compact.join("#")
  end
end
