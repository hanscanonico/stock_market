# frozen_string_literal: true

# The header of a list says what most of its prices share, and a row only what sets its own apart.
module PriceStatesHelper
  LIST_HEADER = "listed_state"

  # :live, :delayed or :paused, or the day of the close.
  def price_state(price) = price.moving? ? shown_status(price.status) : price.closed_on
  def shared_state(prices) = LiveQuotes::PriceList.shared_by_most(prices.map { |price| price_state(price) })

  def state_text(state) = state.is_a?(Date) ? listed_close(state) : t("live_quotes.status.#{state}")
  def state_class(state) = ("live-quote-status is-#{state}" if state.is_a?(Symbol))

  # For several prices, whose times differ.
  def state_tag(state, *classes, **) = tag.span(state_text(state), class: [*classes, state_class(state)], **)

  # Left out where the header says it: +shared+.
  def price_state_tag(price, shared: nil)
    state = price_state(price)
    return if state.nil? || state.to_s == shared.to_s

    text = price.moving? ? moving_status(price) : state_text(state)
    tag.span(text, class: ["asset-table-price-date", state_class(state)])
  end

  # Without an +id+ in a table that the answers redraw whole.
  def price_header(shared, id: LIST_HEADER)
    title = safe_join([t("assets.index.table.price"), header_state_tag(shared, id: id)], " ")
    tag.th(title, scope: "col", class: "asset-table-price")
  end

  # Its value goes with each request of the page, for the rows that rely on it.
  def header_state_tag(shared, id: LIST_HEADER)
    state = state_tag(shared, "asset-table-price-date") if shared
    tag.data(state, value: shared, id: id, data: ({ live_quotes_target: "shared" } if id))
  end

  def header_state_stream(shared, id: LIST_HEADER)
    turbo_stream.replace(id, header_state_tag(shared, id: id), method: :morph)
  end

  # What the header says once the answer is in, for the rows to leave out.
  def answered_state(list, id: LIST_HEADER)
    header_redrawn?(list, id) ? shared_state(list.prices) : header_state(id)
  end

  def answered_header(list, shared, id: LIST_HEADER)
    header_state_stream(shared, id: id) if header_redrawn?(list, id)
  end

  private

  # Not while a price is on its way, as its row stays as it is, nor if it gives the day of rows that no answer redraws.
  def header_redrawn?(list, id)
    said = header_state(id)
    said && list.complete? && !(said.start_with?(/\d/) && list.leaves_rows?)
  end

  # What the header of the open page says, blank if its prices share nothing. Nil on a page without one.
  def header_state(id) = params.permit(shared: {}).dig(:shared, id)&.to_s
end
