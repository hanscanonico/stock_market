# frozen_string_literal: true

# Seven days of round figures over the years of a well-known strategy's page, and what to read on it.
RSpec.shared_context "with stored classics" do
  let(:days) { %w[2007-06-01 2007-12-31 2008-12-31 2021-12-31 2022-12-30 2023-12-29 2024-06-28] }
  let(:market) { [100_000.0, 104_000.0, 65_520.0, 262_080.0, 214_905.6, 268_632.0, 290_000.0] }

  # +later+ is what it ended with from the next first days, a week apart.
  def store(id, values, later: [], **)
    late_starts = later.each.with_index(1).map { |value, weeks| [(Arena::Classic::STARTS_ON + weeks.weeks).iso8601, value] }
    create(:arena_backtest, :classic, example_key: id, equity: days.zip(values), benchmark: days.zip(market),
                                      late_starts: late_starts, final_value: values.last,
                                      ends_on: Date.new(2024, 6, 28), **)
  end

  def text(css) = response.parsed_body.at_css(css).text.squish
  def description = response.parsed_body.at_css("meta[name=description]")["content"]
  def rows = response.parsed_body.css("tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  def form_fields = Rack::Utils.parse_nested_query(URI(response.parsed_body.at_css(".arena-offer a")["href"]).query)
end
